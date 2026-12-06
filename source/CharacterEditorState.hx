package;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxCamera;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.addons.display.FlxGridOverlay;
import flixel.addons.ui.FlxInputText;
import flixel.addons.ui.FlxUICheckBox;
import flixel.group.FlxGroup;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.ui.FlxButton;
import flixel.util.FlxColor;
import haxe.Json;
import Type.ValueType;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.net.FileFilter;
import openfl.net.FileReference;
#if sys
import openfl.display.BitmapData;
import sys.FileSystem;
import sys.io.File;
#end

using StringTools;

class CharacterEditorState extends MusicBeatState
{
	var idInput:FlxInputText;
	var imageInput:FlxInputText;
	var atlasPathInput:FlxInputText;
	var localAtlas:FlxAtlasFrames;
	var loadedAtlasPath:String;
	var animName:FlxInputText;
	var prefixInput:FlxInputText;
	var fpsInput:FlxInputText;
	var indicesInput:FlxInputText;
	var loopCheck:FlxUICheckBox;
	var inputs:Array<FlxInputText> = [];
	var status:FlxText;
	var selectedText:FlxText;
	var frameText:FlxText;
	var listTitle:FlxText;
	var listRows:FlxTypedGroup<FlxText>;
	var characterTab:FlxGroup;
	var animationTab:FlxGroup;
	var activeTab:String = "Character";
	var previewCamera:FlxCamera;
	var uiCamera:FlxCamera;
	var preview:FlxSprite;
	var previewZoom:Float = 1;
	var previewPanX:Float = 0;
	var previewPanY:Float = 0;
	var paused:Bool = false;
	var flipped:Bool = false;
	var pauseButton:FlxButton;
	var tabHighlight:FlxSprite;
	var lastMouseX:Float = 0;
	var lastMouseY:Float = 0;
	var listScroll:Int = 0;
	static inline var LIST_TOP:Int = 122;
	static inline var LIST_ROW_HEIGHT:Int = 26;
	static inline var LIST_VISIBLE:Int = 18;
	var animations:Array<Dynamic> = [];
	var selected:Int = -1;
	var original:Dynamic;
	var initialData:Dynamic;
	var initialID:String;
	var file:FileReference;
	var previousMouseVisible:Bool;
	var savedSnapshot:String;
	var discardAction:String;
	var discardSnapshot:String;
	var pendingSaveSnapshot:String;

	public function new(?initialData:Dynamic, ?initialID:String)
	{
		super();
		this.initialData = initialData;
		this.initialID = initialID;
	}

	override function create():Void
	{
		previousMouseVisible = FlxG.mouse.visible;
		FlxG.mouse.visible = true;
		previewCamera = new FlxCamera(0, 0, 880, FlxG.height);
		uiCamera = new FlxCamera();
		uiCamera.bgColor.alpha = 0;
		FlxG.cameras.reset(previewCamera);
		FlxG.cameras.add(uiCamera);
		FlxCamera.defaultCameras = [uiCamera];

		var grid = FlxGridOverlay.create(40, 40, 880, FlxG.height, true, 0xFF30343F, 0xFF383D49);
		grid.cameras = [previewCamera];
		add(grid);
		add(new FlxSprite(0, 0).makeGraphic(FlxG.width, 46, 0xEE151821));
		add(new FlxText(18, 8, 400, "CHARACTER EDITOR", 22));
		add(new FlxButton(535, 13, "Load JSON", loadFile));
		add(new FlxButton(625, 13, "Save JSON", saveFile));
		add(new FlxButton(715, 13, "New file", newCharacter));
		add(new FlxSprite(0, 46).makeGraphic(220, FlxG.height - 98, 0xDD151821));
		add(new FlxSprite(880, 46).makeGraphic(400, FlxG.height - 98, 0xF21B1E29));
		add(new FlxSprite(0, FlxG.height - 52).makeGraphic(FlxG.width, 52, 0xEE151821));

		listTitle = new FlxText(15, 65, 195, "ANIMATIONS", 16);
		add(listTitle);
		add(new FlxText(15, 91, 195, "Click to select  |  wheel to scroll", 11));
		listRows = new FlxTypedGroup<FlxText>();
		add(listRows);
		selectedText = new FlxText(235, 58, 630, "No animation selected", 18);
		add(selectedText);
		frameText = new FlxText(235, 83, 630, "", 13);
		add(frameText);
		pauseButton = new FlxButton(235, 584, "Pause", togglePause);
		add(pauseButton);
		add(new FlxButton(325, 584, "< Frame", function() stepFrame(-1)));
		add(new FlxButton(415, 584, "Frame >", function() stepFrame(1)));
		add(new FlxButton(505, 584, "Replay", replay));
		add(new FlxButton(595, 584, "Flip view", function()
		{
			if (file != null)
				return;
			flipped = !flipped;
			if (preview != null)
				preview.flipX = flipped;
		}));
		add(new FlxButton(685, 584, "Reset view", resetView));
		add(new FlxText(235, 622, 630, "W/S: select   Space: replay   Wheel: zoom   Right-drag: pan   R: reset view", 12));

		add(new FlxButton(900, 60, "Character", function() setTab("Character")));
		add(new FlxButton(990, 60, "Animations", function() setTab("Animations")));
		tabHighlight = new FlxSprite(900, 85).makeGraphic(80, 3, 0xFF60B9FF);
		add(tabHighlight);

		characterTab = new FlxGroup();
		animationTab = new FlxGroup();
		add(characterTab);
		add(animationTab);

		characterTab.add(new FlxText(900, 115, 360, "CHARACTER FILE", 18));
		idInput = addField(characterTab, "Character ID", 900, 150, "");
		imageInput = addField(characterTab, "Shared atlas name (exported)", 900, 205, "");
		atlasPathInput = addField(characterTab, "PNG/XML atlas path (desktop)", 900, 260, "");
		characterTab.add(new FlxButton(900, 310, "Load atlas", loadLocalAtlas));
		characterTab.add(new FlxButton(990, 310, "Use shared", useSharedAtlas));
		characterTab.add(new FlxText(900, 338, 355, "Example: C:\\MyMod\\images\\samel (or .png / .xml)", 12));
		characterTab.add(new FlxButton(900, 380, "Load JSON", loadFile));
		characterTab.add(new FlxButton(990, 380, "Preview", updatePreview));
		characterTab.add(new FlxButton(1080, 380, "Save JSON", saveFile));
		characterTab.add(new FlxButton(1170, 380, "Offsets", openOffsets));
		characterTab.add(new FlxText(900, 420, 355,
			"Local paths are for preview only. For gameplay, copy PNG/XML to shared images using the exported atlas name, save JSON, and rebuild.", 13));

		animationTab.add(new FlxText(900, 115, 360, "ANIMATION", 18));
		animName = addField(animationTab, "Name", 900, 150, "");
		prefixInput = addField(animationTab, "Atlas prefix", 900, 205, "");
		fpsInput = addField(animationTab, "FPS", 900, 260, "24");
		indicesInput = addField(animationTab, "Frame indices (optional)", 900, 315, "");
		animationTab.add(new FlxText(900, 360, 355, "Comma-separated atlas frame numbers; blank uses all frames.", 12));
		loopCheck = new FlxUICheckBox(900, 390, null, null, "Loop animation", 150);
		animationTab.add(loopCheck);
		animationTab.add(new FlxButton(900, 430, "New", newAnimation));
		animationTab.add(new FlxButton(990, 430, "Apply", applyAnimation));
		animationTab.add(new FlxButton(1080, 430, "Revert", revertAnimation));
		animationTab.add(new FlxButton(1170, 430, "Remove", removeAnimation));
		animationTab.add(new FlxButton(900, 470, "Previous", function() changeAnimation(-1)));
		animationTab.add(new FlxButton(990, 470, "Next", function() changeAnimation(1)));
		animationTab.add(new FlxButton(1080, 470, "Replay", replay));
		animationTab.add(new FlxText(900, 510, 355, "Apply / Enter previews edits. Selecting another animation or saving also applies valid edits.", 13));
		add(new FlxButton(1170, 625, "Back", leave));
		status = new FlxText(16, FlxG.height - 42, FlxG.width - 32, "Load a character JSON or enter an atlas and add an animation.", 14);
		add(status);
		setTab("Character");
		refreshSelection();
		if (initialData != null)
			loadDocument(initialData, initialID);
		else
			loadTemplate();
		savedSnapshot = snapshot();
		super.create();
	}

	function addField(group:FlxGroup, label:String, x:Int, y:Int, value:String):FlxInputText
	{
		group.add(new FlxText(x, y, 355, label, 14));
		var input = new FlxInputText(x, y + 20, 355, value, 14);
		inputs.push(input);
		group.add(input);
		return input;
	}

	function setTab(tab:String):Void
	{
		if (file != null)
			return;
		activeTab = tab;
		characterTab.visible = characterTab.active = tab == "Character";
		animationTab.visible = animationTab.active = tab == "Animations";
		tabHighlight.x = tab == "Character" ? 900 : 990;
		for (input in inputs)
			input.hasFocus = false;
	}

	function currentData():Dynamic
	{
		var data:Dynamic = original == null ? {} : Json.parse(Json.stringify(original));
		data.image = imageInput.text.trim();
		data.animations = animations;
		return data;
	}

	function validateID():Void
	{
		if (!~/^[a-zA-Z0-9_-]+$/.match(idInput.text.trim()))
			throw "ID must use letters, numbers, underscores or hyphens.";
	}

	function applyAnimation():Void
	{
		if (file != null)
			return;
		if (commitAnimation())
			updatePreview();
	}

	function commitPendingAnimation():Bool
	{
		return !hasPendingAnimation() || commitAnimation();
	}

	function commitAnimation():Bool
	{
		try
		{
			var name = animName.text.trim();
			var prefix = prefixInput.text.trim();
			if (name.length == 0 || prefix.length == 0)
				throw "Enter an animation name and atlas prefix.";
			var fpsText = fpsInput.text.trim();
			var fps = Std.parseInt(fpsText);
			if (fps == null || fps <= 0 || !~/^[0-9]+$/.match(fpsText))
				throw "FPS must be a positive whole number.";
			for (i in 0...animations.length)
				if (i != selected && animations[i].name == name)
					throw 'Animation "' + name + '" already exists.';
			var indices:Array<Int> = [];
			var indicesText = indicesInput.text.trim();
			if (indicesText.length > 0)
			{
				for (part in indicesText.split(","))
				{
					part = part.trim();
					var index = Std.parseInt(part);
					if (index == null || index < 0 || !~/^[0-9]+$/.match(part))
						throw "Indices must be comma-separated non-negative integers.";
					indices.push(index);
				}
			}
			var anim:Dynamic = selected >= 0 ? Json.parse(Json.stringify(animations[selected])) : {};
			anim.name = name;
			anim.prefix = prefix;
			anim.fps = fps;
			anim.loop = loopCheck.checked;
			if (indices.length > 0)
				anim.indices = indices;
			else
				Reflect.deleteField(anim, "indices");
			if (selected < 0)
			{
				animations.push(anim);
				selected = animations.length - 1;
			}
			else
				animations[selected] = anim;
			animName.text = name;
			prefixInput.text = prefix;
			fpsInput.text = Std.string(fps);
			indicesInput.text = indices.join(",");
			refreshSelection();
			return true;
		}
		catch (e:Dynamic)
		{
			showStatus("Cannot apply: " + Std.string(e), true);
			return false;
		}
	}

	function newAnimation():Void
	{
		if (file != null || !commitPendingAnimation())
			return;
		clearAnimationFields();
		clearPreview();
		setTab("Animations");
	}

	function clearAnimationFields():Void
	{
		selected = -1;
		animName.text = "";
		prefixInput.text = "";
		fpsInput.text = "24";
		indicesInput.text = "";
		loopCheck.checked = false;
		refreshSelection();
	}

	function revertAnimation():Void
	{
		if (file != null)
			return;
		if (selected < 0)
			clearAnimationFields();
		else
			selectAnimation(selected);
		showStatus("Animation fields reverted.");
	}

	function removeAnimation():Void
	{
		if (file != null)
			return;
		if (selected < 0)
		{
			showStatus("Select an animation first.", true);
			return;
		}
		if (!allowDiscardAnimation("Remove"))
			return;
		animations.splice(selected, 1);
		if (animations.length == 0)
		{
			clearAnimationFields();
			clearPreview();
			showStatus("Animation removed.");
		}
		else
			selectAnimation(Std.int(Math.min(selected, animations.length - 1)));
	}

	function changeAnimation(change:Int):Void
	{
		if (file != null || !commitPendingAnimation())
			return;
		if (animations.length == 0)
		{
			showStatus("No animations to select.", true);
			return;
		}
		selectAnimation(selected < 0 ? 0 : (selected + change + animations.length) % animations.length);
	}

	function allowDiscardAnimation(action:String):Bool
	{
		if (!hasPendingAnimation())
			return true;
		var current = snapshot() + "\n" + animName.text + "\n" + prefixInput.text + "\n" + fpsInput.text
			+ "\n" + indicesInput.text + "\n" + loopCheck.checked;
		if (discardAction == action && discardSnapshot == current)
		{
			discardAction = null;
			return true;
		}
		discardAction = action;
		discardSnapshot = current;
		showStatus('Unapplied fields: click ' + action + ' again to discard them.', true);
		return false;
	}

	function selectAnimation(index:Int):Void
	{
		selected = index;
		var anim = animations[index];
		animName.text = anim.name;
		prefixInput.text = anim.prefix;
		fpsInput.text = Std.string(anim.fps == null ? 24 : anim.fps);
		indicesInput.text = anim.indices == null ? "" : (cast anim.indices : Array<Dynamic>).join(",");
		loopCheck.checked = anim.loop == true;
		refreshSelection();
		if (imageInput.text.trim().length > 0 || atlasPathInput.text.trim().length > 0)
			updatePreview();
		else
			clearPreview();
	}

	function refreshSelection(keepSelectedVisible:Bool = true):Void
	{
		selectedText.text = selected < 0 ? "New animation" : 'Animation: ' + animations[selected].name;
		listTitle.text = 'ANIMATIONS (' + animations.length + ')';
		if (selected >= 0 && keepSelectedVisible)
		{
			if (selected < listScroll)
				listScroll = selected;
			if (selected >= listScroll + LIST_VISIBLE)
				listScroll = selected - LIST_VISIBLE + 1;
		}
		listScroll = Std.int(Math.max(0, Math.min(listScroll, animations.length - LIST_VISIBLE)));
		listRows.forEach(function(text:FlxText) text.destroy());
		listRows.clear();
		var last = Std.int(Math.min(animations.length, listScroll + LIST_VISIBLE));
		for (i in listScroll...last)
		{
			var text = new FlxText(15, LIST_TOP + (i - listScroll) * LIST_ROW_HEIGHT, 195,
				(i == selected ? "> " : "  ") + animations[i].name, 14);
			text.color = i == selected ? FlxColor.YELLOW : FlxColor.WHITE;
			listRows.add(text);
		}
		if (animations.length == 0)
			listRows.add(new FlxText(15, LIST_TOP, 195, "No animations yet.\nOpen Animations and press New.", 13));
	}

	function makePreview(data:Dynamic, requireAll:Bool):FlxSprite
	{
		ensureLocalAtlas();
		var sprite = new FlxSprite();
		try
		{
			CharacterDefinition.populate(sprite, data, requireAll, localAtlas);
			return sprite;
		}
		catch (e:Dynamic)
		{
			sprite.destroy();
			throw e;
		}
	}

	function loadLocalAtlas():Void
	{
		if (file != null)
			return;
		try
		{
			if (atlasPathInput.text.trim().length == 0)
				throw "Enter the atlas file path first.";
			ensureLocalAtlas(true);
			if (animations.length > 0)
				updatePreview();
			else
				showStatus("Atlas loaded. Add an animation on the Animations tab.");
		}
		catch (error:Dynamic)
		{
			clearPreview();
			showStatus("Could not load atlas: " + Std.string(error), true);
		}
	}

	function useSharedAtlas():Void
	{
		if (file != null)
			return;
		atlasPathInput.text = "";
		clearPreview();
		releaseLocalAtlas();
		updatePreview();
	}

	function ensureLocalAtlas(forceReload:Bool = false):Void
	{
		var path = atlasPathInput.text.trim();
		if (path.length >= 2 && path.charAt(0) == '"' && path.charAt(path.length - 1) == '"')
			path = path.substr(1, path.length - 2);
		if (path.length == 0)
		{
			if (localAtlas != null)
			{
				clearPreview();
				releaseLocalAtlas();
			}
			return;
		}
		if (path.toLowerCase().endsWith(".png") || path.toLowerCase().endsWith(".xml"))
			path = path.substr(0, path.length - 4);
		if (!forceReload && localAtlas != null && loadedAtlasPath == path)
			return;
		#if sys
		var pngPath = path + ".png";
		var xmlPath = path + ".xml";
		if (!FileSystem.exists(pngPath) || FileSystem.isDirectory(pngPath))
			throw "PNG file not found: " + pngPath;
		if (!FileSystem.exists(xmlPath) || FileSystem.isDirectory(xmlPath))
			throw "XML file not found: " + xmlPath;
		var description = File.getContent(xmlPath);
		var root = Xml.parse(description).firstElement();
		if (root == null || root.nodeName != "TextureAtlas" || !root.elementsNamed("SubTexture").hasNext())
			throw "Expected a Sparrow TextureAtlas with SubTexture frames.";
		var bitmap = BitmapData.fromFile(pngPath);
		if (bitmap == null)
			throw "Could not decode PNG: " + pngPath;
		var graphic:FlxGraphic = null;
		var frames:FlxAtlasFrames = null;
		try
		{
			graphic = FlxG.bitmap.add(bitmap, true);
			if (graphic == null)
				throw "Could not create atlas graphic.";
			graphic.persist = true;
			frames = FlxAtlasFrames.fromSparrow(graphic, description);
			if (frames == null || frames.frames.length == 0)
				throw "The atlas contains no usable frames.";
		}
		catch (error:Dynamic)
		{
			if (graphic != null)
				FlxG.bitmap.remove(graphic);
			else
				bitmap.dispose();
			throw error;
		}
		clearPreview();
		releaseLocalAtlas();
		localAtlas = frames;
		loadedAtlasPath = path;
		#else
		throw "Local atlas paths are only available in desktop builds. Use a registered shared atlas in this build.";
		#end
	}

	function releaseLocalAtlas():Void
	{
		if (localAtlas != null)
		{
			FlxG.bitmap.remove(localAtlas.parent);
			localAtlas = null;
		}
		loadedAtlasPath = null;
	}

	function updatePreview():Void
	{
		if (file != null || !commitPendingAnimation())
			return;
		try
		{
			if (animations.length == 0)
				throw "Add at least one animation first.";
			var data = currentData();
			data.animations = [selected >= 0 ? animations[selected] : animations[0]];
			var sprite = makePreview(data, false);
			var name:String = selected >= 0 ? animations[selected].name : animations[0].name;
			sprite.animation.play(name, true);
			clearPreview();
			preview = sprite;
			preview.cameras = [previewCamera];
			preview.flipX = flipped;
			preview.animation.paused = paused;
			preview.antialiasing = true;
			positionPreview();
			add(preview);
			showStatus("Preview loaded.");
		}
		catch (e:Dynamic)
		{
			clearPreview();
			showStatus("Preview failed: " + Std.string(e), true);
		}
	}

	function positionPreview():Void
	{
		if (preview == null)
			return;
		preview.scale.set(1, 1);
		preview.updateHitbox();
		var scale = Math.min(1, Math.min(610 / preview.width, 440 / preview.height)) * previewZoom;
		preview.scale.set(scale, scale);
		preview.updateHitbox();
		preview.setPosition(550 + previewPanX - preview.width / 2, 340 + previewPanY - preview.height / 2);
	}

	function resetView():Void
	{
		if (file != null)
			return;
		previewZoom = 1;
		previewPanX = previewPanY = 0;
		positionPreview();
	}

	function togglePause():Void
	{
		if (file != null)
			return;
		paused = !paused;
		pauseButton.label.text = paused ? "Play" : "Pause";
		if (preview != null)
			preview.animation.paused = paused;
	}

	function stepFrame(change:Int):Void
	{
		if (file != null || preview == null || preview.animation.curAnim == null)
			return;
		paused = true;
		pauseButton.label.text = "Play";
		preview.animation.paused = true;
		var anim = preview.animation.curAnim;
		anim.curFrame = (anim.curFrame + change + anim.numFrames) % anim.numFrames;
	}

	function changeZoom(change:Float):Void
	{
		previewZoom = Math.max(0.2, Math.min(3, previewZoom + change));
		positionPreview();
	}

	function replay():Void
	{
		if (file != null || !commitPendingAnimation())
			return;
		paused = false;
		pauseButton.label.text = "Pause";
		updatePreview();
	}

	function clearPreview():Void
	{
		if (preview != null)
		{
			remove(preview);
			preview.destroy();
			preview = null;
		}
		if (frameText != null)
			frameText.text = "";
	}

	function loadFile():Void
	{
		if (file != null)
			return;
		if (!allowDiscard("Load JSON"))
			return;
		file = new FileReference();
		file.addEventListener(Event.SELECT, onSelect);
		file.addEventListener(Event.COMPLETE, onLoad);
		file.addEventListener(Event.CANCEL, onCancel);
		file.addEventListener(IOErrorEvent.IO_ERROR, onError);
		try
		{
			if (!file.browse([new FileFilter("Character JSON", "*.json")]))
			{
				if (file != null)
					clearFile();
				showStatus("Could not open the file dialog.", true);
			}
		}
		catch (e:Dynamic)
		{
			if (file != null)
				clearFile();
			showStatus("Could not open the file dialog: " + Std.string(e), true);
		}
	}

	function onSelect(_):Void
	{
		try
		{
			file.load();
		}
		catch (e:Dynamic)
		{
			if (file != null)
				clearFile();
			showStatus("Could not load JSON: " + Std.string(e), true);
		}
	}

	function onLoad(_):Void
	{
		try
		{
			var data:Dynamic = Json.parse(file.data.toString());
			CharacterDefinition.validateData(data, false);
			var filename = file.name;
			clearFile();
			loadDocument(data, filename.toLowerCase().endsWith(".json") ? filename.substr(0, filename.length - 5) : filename);
			savedSnapshot = snapshot();
		}
		catch (e:Dynamic)
		{
			showStatus("Could not load JSON: " + Std.string(e), true);
		}
		if (file != null)
			clearFile();
	}

	function loadDocument(data:Dynamic, id:String):Void
	{
		original = Json.parse(Json.stringify(data));
		animations = cast original.animations;
		idInput.text = id;
		imageInput.text = original.image;
		listScroll = 0;
		paused = false;
		pauseButton.label.text = "Pause";
		flipped = false;
		clearAnimationFields();
		clearPreview();
		releaseLocalAtlas();
		atlasPathInput.text = "";
		resetView();
		if (animations.length > 0)
			selectAnimation(0);
		else
			showStatus("Loaded JSON. Open Animations and add an entry.");
	}

	function loadTemplate():Void
	{
		var data:Dynamic = {
			image: "DADDY_DEAREST",
			animations: [
				{name: "idle", prefix: "Dad idle dance", fps: 24, loop: false},
				{name: "singLEFT", prefix: "Dad Sing Note LEFT", fps: 24, loop: false},
				{name: "singDOWN", prefix: "Dad Sing Note DOWN", fps: 24, loop: false},
				{name: "singUP", prefix: "Dad Sing Note UP", fps: 24, loop: false},
				{name: "singRIGHT", prefix: "Dad Sing Note RIGHT", fps: 24, loop: false}
			]
		};
		loadDocument(data, "new-character");
	}

	function newCharacter():Void
	{
		if (file != null || !allowDiscard("New file"))
			return;
		loadTemplate();
		setTab("Character");
	}

	function saveFile():Void
	{
		if (file != null || !commitPendingAnimation())
			return;
		try
		{
			validateID();
			var image = imageInput.text.trim();
			if (image.length == 0)
				throw "Enter the shared atlas name to export.";
			if (image.indexOf(":") >= 0 || image.indexOf("\\") >= 0 || image.startsWith("/")
				|| image.toLowerCase().endsWith(".png") || image.toLowerCase().endsWith(".xml"))
				throw "Use a relative shared atlas name without an extension; put the disk path in the atlas path field.";
			var data = currentData();
			var validation = makePreview(data, true);
			validation.destroy();
			file = new FileReference();
			file.addEventListener(Event.COMPLETE, onSave);
			file.addEventListener(Event.CANCEL, onCancel);
			file.addEventListener(IOErrorEvent.IO_ERROR, onError);
			pendingSaveSnapshot = snapshot();
			file.save(Json.stringify(data, null, "  "), idInput.text.trim() + ".json");
		}
		catch (e:Dynamic)
		{
			if (file != null)
				clearFile();
			showStatus("Could not save: " + Std.string(e), true);
		}
	}

	function openOffsets():Void
	{
		if (file != null || !commitPendingAnimation())
			return;
		try
		{
			if (atlasPathInput.text.trim().length > 0)
				throw "Copy the atlas to shared images and rebuild, then use Use shared before opening offsets.";
			validateID();
			var name = idInput.text.trim();
			if (!openfl.utils.Assets.exists(Paths.json("characters/" + name, "shared")))
				throw "Save this JSON in shared data/characters and rebuild before opening offsets.";
			if (!sameJson(currentData(), CharacterDefinition.readData(name)))
				throw "Save this JSON and rebuild before opening offsets, so the offset editor uses your latest changes.";
			FlxG.switchState(new OffsetEditorState(name, "stage", false, currentData(), name));
		}
		catch (e:Dynamic)
		{
			showStatus(Std.string(e), true);
		}
	}

	function onSave(_):Void
	{
		savedSnapshot = pendingSaveSnapshot;
		pendingSaveSnapshot = null;
		showStatus(atlasPathInput.text.trim().length == 0 ? "Saved. Put JSON in assets/shared/data/characters and rebuild."
			: "Saved JSON. Copy PNG/XML to shared images using the exported atlas name, then rebuild.");
		clearFile();
	}

	function onCancel(_):Void
	{
		pendingSaveSnapshot = null;
		showStatus("File selection cancelled.");
		clearFile();
	}

	function onError(event:IOErrorEvent):Void
	{
		pendingSaveSnapshot = null;
		showStatus("File error: " + event.text, true);
		clearFile();
	}

	function clearFile():Void
	{
		file.removeEventListener(Event.SELECT, onSelect);
		file.removeEventListener(Event.COMPLETE, onLoad);
		file.removeEventListener(Event.COMPLETE, onSave);
		file.removeEventListener(Event.CANCEL, onCancel);
		file.removeEventListener(IOErrorEvent.IO_ERROR, onError);
		file = null;
	}

	function showStatus(message:String, error:Bool = false):Void
	{
		status.text = message;
		status.color = error ? FlxColor.RED : FlxColor.WHITE;
		if (error)
			FlxG.log.warn(message);
	}

	function hasPendingAnimation():Bool
	{
		if (selected < 0)
			return animName.text.trim().length > 0 || prefixInput.text.trim().length > 0 || indicesInput.text.trim().length > 0
				|| fpsInput.text.trim() != "24" || loopCheck.checked;
		var anim = animations[selected];
		var indices = anim.indices == null ? "" : (cast anim.indices : Array<Dynamic>).join(",");
		return animName.text.trim() != anim.name || prefixInput.text.trim() != anim.prefix
			|| fpsInput.text.trim() != Std.string(anim.fps == null ? 24 : anim.fps)
			|| indicesInput.text.trim() != indices || loopCheck.checked != (anim.loop == true);
	}

	function snapshot():String
	{
		return idInput.text + "\n" + Json.stringify(currentData());
	}

	function allowDiscard(action:String):Bool
	{
		if (!hasPendingAnimation() && snapshot() == savedSnapshot)
			return true;
		var current = snapshot() + "\n" + animName.text + "\n" + prefixInput.text + "\n" + fpsInput.text
			+ "\n" + indicesInput.text + "\n" + loopCheck.checked;
		if (discardAction == action && discardSnapshot == current)
		{
			discardAction = null;
			return true;
		}
		discardAction = action;
		discardSnapshot = current;
		showStatus('Unsaved changes: click ' + action + ' again to discard them.', true);
		return false;
	}

	static function sameJson(a:Dynamic, b:Dynamic):Bool
	{
		if (a == null || b == null)
			return a == b;
		if (Std.isOfType(a, Array))
		{
			if (!Std.isOfType(b, Array))
				return false;
			var left:Array<Dynamic> = cast a;
			var right:Array<Dynamic> = cast b;
			if (left.length != right.length)
				return false;
			for (i in 0...left.length)
				if (!sameJson(left[i], right[i]))
					return false;
			return true;
		}
		if (Type.typeof(a) == TObject)
		{
			if (Type.typeof(b) != TObject)
				return false;
			var fields = Reflect.fields(a);
			if (fields.length != Reflect.fields(b).length)
				return false;
			for (field in fields)
				if (!Reflect.hasField(b, field) || !sameJson(Reflect.field(a, field), Reflect.field(b, field)))
					return false;
			return true;
		}
		return a == b;
	}

	override function update(elapsed:Float):Void
	{
		characterTab.active = file == null && activeTab == "Character";
		animationTab.active = file == null && activeTab == "Animations";
		super.update(elapsed);
		if (preview != null && preview.animation.curAnim != null)
		{
			var anim = preview.animation.curAnim;
			frameText.text = 'Frame ${anim.curFrame + 1}/${anim.numFrames}   ${anim.frameRate} FPS'
				+ (paused ? "   PAUSED" : "") + '   Zoom: ' + Std.int(previewZoom * 100) + "%";
		}
		selectedText.text = (selected < 0 ? "New animation" : 'Animation: ' + animations[selected].name)
			+ (hasPendingAnimation() || snapshot() != savedSnapshot ? "  * unsaved" : "");
		var mouseX = FlxG.mouse.screenX;
		var mouseY = FlxG.mouse.screenY;
		var deltaX = mouseX - lastMouseX;
		var deltaY = mouseY - lastMouseY;
		lastMouseX = mouseX;
		lastMouseY = mouseY;
		if (file != null)
			return;
		if (FlxG.mouse.justPressed && mouseX < 220 && mouseY >= LIST_TOP)
		{
			var row = Std.int((mouseY - LIST_TOP) / LIST_ROW_HEIGHT);
			var index = listScroll + row;
			if (row < LIST_VISIBLE && index < animations.length && commitPendingAnimation())
			{
				selectAnimation(index);
				setTab("Animations");
			}
		}
		if (FlxG.mouse.wheel != 0 && mouseX < 220)
		{
			listScroll -= FlxG.mouse.wheel;
			refreshSelection(false);
		}
		if (FlxG.mouse.pressedRight && !FlxG.mouse.justPressedRight && mouseX > 220 && mouseX < 880
			&& mouseY > 110 && mouseY < 580)
		{
			previewPanX += deltaX;
			previewPanY += deltaY;
			positionPreview();
		}
		for (input in inputs)
			if (input.hasFocus)
			{
				if (FlxG.keys.justPressed.ENTER)
				{
					input.hasFocus = false;
					updatePreview();
				}
				return;
			}
		if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S)
		{
			saveFile();
			return;
		}
		if (FlxG.keys.justPressed.W)
			changeAnimation(-1);
		if (FlxG.keys.justPressed.S)
			changeAnimation(1);
		if (FlxG.keys.justPressed.SPACE)
			replay();
		if (FlxG.keys.justPressed.R)
			resetView();
		if (FlxG.keys.justPressed.ESCAPE)
			leave();
		if (FlxG.keys.justPressed.TAB)
			setTab(activeTab == "Character" ? "Animations" : "Character");
		if (FlxG.mouse.wheel != 0 && mouseX > 220 && mouseX < 880)
			changeZoom(FlxG.mouse.wheel * 0.1);
	}

	function leave():Void
	{
		if (file == null && allowDiscard("Back"))
			FlxG.switchState(new OptionsMenu());
	}

	override function destroy():Void
	{
		if (file != null)
			clearFile();
		FlxG.mouse.visible = previousMouseVisible;
		super.destroy();
		releaseLocalAtlas();
	}
}
