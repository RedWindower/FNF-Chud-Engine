package;

import EditorData.CharacterAnimData;
import EditorData.CharacterData;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.addons.display.FlxGridOverlay;
import flixel.addons.ui.FlxUI;
import flixel.addons.ui.FlxUICheckBox;
import flixel.addons.ui.FlxUIDropDownMenu;
import flixel.addons.ui.FlxUIInputText;
import flixel.addons.ui.FlxUINumericStepper;
import flixel.addons.ui.FlxUITabMenu;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.ui.FlxButton;
import flixel.util.FlxColor;
import haxe.Json;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.net.FileFilter;
import openfl.net.FileReference;
import openfl.utils.Assets as OpenFlAssets;

using StringTools;

/**
 * Full Character Editor for Kade Engine 1.7.
 * Creates/edits Character JSON files and Kade Engine *Offsets.txt files.
 */
class CharacterEditorState extends MusicBeatState
{
	var _saveFile:FileReference;
	var _loadFile:FileReference;

	var daChar:String = 'bf';
	var fromEditors:Bool = true;
	var charData:CharacterData;
	var characters:Array<String> = [];

	var camGame:FlxCamera;
	var camHUD:FlxCamera;
	var camFollow:FlxObject;

	// Background layers
	var bgGrid:FlxSprite;
	var bgStageBack:FlxSprite;
	var bgStageFront:FlxSprite;
	var bgStageCurtains:FlxSprite;
	var bgMode:Int = 0; // 0 = Stage, 1 = Grid

	// Character preview & ghost
	var previewChar:FlxSprite;
	var ghostChar:FlxSprite;
	var basePos:FlxPoint = new FlxPoint(420, 120);
	var animOffsets:Map<String, Array<Int>> = new Map<String, Array<Int>>();
	var curAnimIndex:Int = 0;
	var ghostAnimName:String = 'idle';
	var showGhost:Bool = true;
	var showCamPointer:Bool = true;
	var isPlayerPreview:Bool = false;

	// Camera target marker
	var camPointerH:FlxSprite;
	var camPointerV:FlxSprite;

	// HUD elements
	var animListTexts:FlxTypedGroup<FlxText>;
	var headerText:FlxText;
	var statusText:FlxText;
	var helpText:FlxText;
	var healthBarPreview:FlxSprite;
	var healthBarBorder:FlxSprite;
	var iconPreview:HealthIcon;
	var showHelp:Bool = true;
	var statusTimer:Float = 0;

	// UI
	var UI_box:FlxUITabMenu;
	var inputTexts:Array<FlxUIInputText> = [];

	// Character tab controls
	var charDropDown:FlxUIDropDownMenu;
	var nameInput:FlxUIInputText;
	var imageInput:FlxUIInputText;
	var atlasDropDown:FlxUIDropDownMenu;
	var iconInput:FlxUIInputText;
	var scaleStepper:FlxUINumericStepper;
	var singDurStepper:FlxUINumericStepper;
	var posXStepper:FlxUINumericStepper;
	var posYStepper:FlxUINumericStepper;
	var camXStepper:FlxUINumericStepper;
	var camYStepper:FlxUINumericStepper;
	var colorRStepper:FlxUINumericStepper;
	var colorGStepper:FlxUINumericStepper;
	var colorBStepper:FlxUINumericStepper;
	var flipXCheck:FlxUICheckBox;
	var noAACheck:FlxUICheckBox;
	var isPlayerCheck:FlxUICheckBox;
	var ghostCheck:FlxUICheckBox;
	var camMarkerCheck:FlxUICheckBox;

	// Animations tab controls
	var animDropDown:FlxUIDropDownMenu;
	var animNameInput:FlxUIInputText;
	var animPrefixInput:FlxUIInputText;
	var animIndicesInput:FlxUIInputText;
	var animFpsStepper:FlxUINumericStepper;
	var animLoopCheck:FlxUICheckBox;
	var animOffXStepper:FlxUINumericStepper;
	var animOffYStepper:FlxUINumericStepper;

	// Mouse dragging state
	var dragging:Bool = false;
	var dragStartMouse:FlxPoint = new FlxPoint();
	var dragStartOffset:FlxPoint = new FlxPoint();
	var panning:Bool = false;
	var panStartMouse:FlxPoint = new FlxPoint();
	var panStartCam:FlxPoint = new FlxPoint();

	public function new(daChar:String = 'bf', ?fromEditors:Bool = true)
	{
		super();
		this.daChar = daChar;
		this.fromEditors = fromEditors;
	}

	override function create()
	{
		FlxG.mouse.visible = true;

		if (FlxG.save.data.showHelp != null)
			showHelp = FlxG.save.data.showHelp;

		camGame = new FlxCamera();
		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		FlxG.cameras.reset(camGame);
		FlxG.cameras.add(camHUD);
		FlxCamera.defaultCameras = [camGame];

		// Backgrounds
		bgGrid = FlxGridOverlay.create(40, 40, 2560, 1440, true, 0xFF2B2B33, 0xFF1F1F26);
		bgGrid.screenCenter();
		bgGrid.scrollFactor.set(0.5, 0.5);
		bgGrid.visible = false;
		add(bgGrid);

		bgStageBack = new FlxSprite(-600, -200).loadGraphic(Paths.image('stageback', 'shared'));
		bgStageBack.scrollFactor.set(0.9, 0.9);
		bgStageBack.antialiasing = FlxG.save.data.antialiasing;
		add(bgStageBack);

		bgStageFront = new FlxSprite(-650, 600).loadGraphic(Paths.image('stagefront', 'shared'));
		bgStageFront.setGraphicSize(Std.int(bgStageFront.width * 1.1));
		bgStageFront.updateHitbox();
		bgStageFront.scrollFactor.set(0.9, 0.9);
		bgStageFront.antialiasing = FlxG.save.data.antialiasing;
		add(bgStageFront);

		bgStageCurtains = new FlxSprite(-500, -300).loadGraphic(Paths.image('stagecurtains', 'shared'));
		bgStageCurtains.setGraphicSize(Std.int(bgStageCurtains.width * 0.9));
		bgStageCurtains.updateHitbox();
		bgStageCurtains.scrollFactor.set(1.3, 1.3);
		bgStageCurtains.antialiasing = FlxG.save.data.antialiasing;
		add(bgStageCurtains);

		// Character sprites
		ghostChar = new FlxSprite(basePos.x, basePos.y);
		ghostChar.alpha = 0.45;
		add(ghostChar);

		previewChar = new FlxSprite(basePos.x, basePos.y);
		add(previewChar);

		// Camera target crosshair
		camPointerH = new FlxSprite().makeGraphic(44, 4, FlxColor.CYAN);
		camPointerV = new FlxSprite().makeGraphic(4, 44, FlxColor.CYAN);
		add(camPointerH);
		add(camPointerV);

		// Camera follow object
		camFollow = new FlxObject(640, 360, 2, 2);
		add(camFollow);
		camGame.follow(camFollow);

		// HUD Elements
		animListTexts = new FlxTypedGroup<FlxText>();
		animListTexts.cameras = [camHUD];
		add(animListTexts);

		headerText = new FlxText(250, 14, 0, "CHARACTER EDITOR", 22);
		headerText.setFormat("VCR OSD Mono", 22, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		headerText.scrollFactor.set();
		headerText.cameras = [camHUD];
		add(headerText);

		statusText = new FlxText(250, 42, 0, "", 16);
		statusText.setFormat("VCR OSD Mono", 16, FlxColor.LIME, LEFT, OUTLINE, FlxColor.BLACK);
		statusText.scrollFactor.set();
		statusText.cameras = [camHUD];
		add(statusText);

		// Healthbar color + Icon preview on bottom-left HUD
		healthBarBorder = new FlxSprite(16, FlxG.height - 54).makeGraphic(244, 24, FlxColor.BLACK);
		healthBarBorder.scrollFactor.set();
		healthBarBorder.cameras = [camHUD];
		add(healthBarBorder);

		healthBarPreview = new FlxSprite(18, FlxG.height - 52).makeGraphic(240, 20, FlxColor.WHITE);
		healthBarPreview.scrollFactor.set();
		healthBarPreview.cameras = [camHUD];
		add(healthBarPreview);

		iconPreview = new HealthIcon('bf', false);
		iconPreview.setGraphicSize(72, 72);
		iconPreview.updateHitbox();
		iconPreview.setPosition(268, FlxG.height - 82);
		iconPreview.scrollFactor.set();
		iconPreview.cameras = [camHUD];
		add(iconPreview);

		// Load character data
		characters = EditorData.getCharacterList();
		if (characters.length == 0)
			characters = ['bf', 'dad', 'gf'];
		charData = EditorData.getDefaultCharacterData(daChar);

		// Build UI Box
		var tabs = [
			{name: "Character", label: "Character"},
			{name: "Animations", label: "Animations"}
		];
		UI_box = new FlxUITabMenu(null, tabs, true);
		UI_box.scrollFactor.set();
		UI_box.resize(310, 500);
		UI_box.x = FlxG.width - UI_box.width - 14;
		UI_box.y = 14;
		add(UI_box);

		addCharacterTab();
		addAnimationsTab();
		UI_box.cameras = [camHUD];

		addHelpText();

		rebuildCharacterSprite();
		syncUIFromData();
		updateHealthPreview();
		updateCamPointer();
		refreshAnimListUI();

		super.create();
	}

	function resetToDefault():Void
	{
		charData = EditorData.getDefaultCharacterData(daChar);
		curAnimIndex = 0;
		rebuildCharacterSprite();
		syncUIFromData();
		updateHealthPreview();
		updateCamPointer();
		refreshAnimListUI();
		setStatus("Loaded preset: " + daChar);
	}

	function addCharacterTab():Void
	{
		var tab = new FlxUI(null, UI_box);
		tab.name = "Character";

		var presetLabel = new FlxText(10, 6, 0, "Load Preset:");
		var nameLabel = new FlxText(155, 6, 0, "Char ID / Name:");
		nameInput = new FlxUIInputText(155, 22, 138, charData.name, 10);
		inputTexts.push(nameInput);

		var imgLabel = new FlxText(10, 52, 0, "Image File (images/characters/):");
		imageInput = new FlxUIInputText(10, 68, 200, charData.image, 10);
		inputTexts.push(imageInput);
		var reloadBtn = new FlxButton(216, 66, "Reload", function()
		{
			charData.image = imageInput.text.trim();
			rebuildCharacterSprite();
			setStatus("Reloaded image: " + charData.image);
		});

		var atlasLabel = new FlxText(10, 96, 0, "Atlas Type:");
		var iconLabel = new FlxText(155, 96, 0, "Health Icon:");
		iconInput = new FlxUIInputText(155, 112, 138, charData.healthIcon, 10);
		inputTexts.push(iconInput);

		var scaleLabel = new FlxText(10, 146, 0, "Scale:");
		scaleStepper = new FlxUINumericStepper(10, 162, 0.05, charData.scale, 0.1, 10.0, 2);
		scaleStepper.name = 'char_scale';

		var singLabel = new FlxText(155, 146, 0, "Sing Duration:");
		singDurStepper = new FlxUINumericStepper(155, 162, 0.1, charData.singDuration, 0.5, 20.0, 1);
		singDurStepper.name = 'char_sing';

		var posXLabel = new FlxText(10, 192, 0, "Char Pos X:");
		posXStepper = new FlxUINumericStepper(10, 208, 10, charData.position[0], -2000, 2000, 0);
		posXStepper.name = 'pos_x';

		var posYLabel = new FlxText(155, 192, 0, "Char Pos Y:");
		posYStepper = new FlxUINumericStepper(155, 208, 10, charData.position[1], -2000, 2000, 0);
		posYStepper.name = 'pos_y';

		var camXLabel = new FlxText(10, 238, 0, "Cam Offset X:");
		camXStepper = new FlxUINumericStepper(10, 254, 10, charData.cameraPosition[0], -2000, 2000, 0);
		camXStepper.name = 'cam_x';

		var camYLabel = new FlxText(155, 238, 0, "Cam Offset Y:");
		camYStepper = new FlxUINumericStepper(155, 254, 10, charData.cameraPosition[1], -2000, 2000, 0);
		camYStepper.name = 'cam_y';

		var colLabel = new FlxText(10, 284, 0, "Healthbar Color (R / G / B):");
		colorRStepper = new FlxUINumericStepper(10, 300, 10, charData.healthbarColors[0], 0, 255, 0);
		colorRStepper.name = 'col_r';
		colorGStepper = new FlxUINumericStepper(105, 300, 10, charData.healthbarColors[1], 0, 255, 0);
		colorGStepper.name = 'col_g';
		colorBStepper = new FlxUINumericStepper(200, 300, 10, charData.healthbarColors[2], 0, 255, 0);
		colorBStepper.name = 'col_b';

		flipXCheck = new FlxUICheckBox(10, 330, null, null, "Flip X (F)", 120);
		flipXCheck.checked = charData.flipX;
		flipXCheck.callback = function()
		{
			charData.flipX = flipXCheck.checked;
			applyVisualFlags();
		};

		noAACheck = new FlxUICheckBox(155, 330, null, null, "No Antialiasing", 130);
		noAACheck.checked = charData.noAntialiasing;
		noAACheck.callback = function()
		{
			charData.noAntialiasing = noAACheck.checked;
			applyVisualFlags();
		};

		isPlayerCheck = new FlxUICheckBox(10, 354, null, null, "Player Preview", 120);
		isPlayerCheck.checked = isPlayerPreview;
		isPlayerCheck.callback = function()
		{
			isPlayerPreview = isPlayerCheck.checked;
			applyVisualFlags();
			updateCamPointer();
		};

		ghostCheck = new FlxUICheckBox(155, 354, null, null, "Show Ghost (G)", 130);
		ghostCheck.checked = showGhost;
		ghostCheck.callback = function()
		{
			showGhost = ghostCheck.checked;
			ghostChar.visible = showGhost;
		};

		camMarkerCheck = new FlxUICheckBox(10, 378, null, null, "Cam Marker (C)", 130);
		camMarkerCheck.checked = showCamPointer;
		camMarkerCheck.callback = function()
		{
			showCamPointer = camMarkerCheck.checked;
			updateCamPointer();
		};

		var bgToggleBtn = new FlxButton(155, 376, "Toggle BG", function()
		{
			bgMode = (bgMode + 1) % 2;
			bgGrid.visible = (bgMode == 1);
			bgStageBack.visible = (bgMode == 0);
			bgStageFront.visible = (bgMode == 0);
			bgStageCurtains.visible = (bgMode == 0);
		});

		var saveJsonBtn = new FlxButton(10, 412, "Save JSON", function()
		{
			saveCharacterJson();
		});

		var loadJsonBtn = new FlxButton(105, 412, "Load JSON", function()
		{
			loadCharacterJsonDialog();
		});

		var saveOffBtn = new FlxButton(200, 412, "Save Offsets", function()
		{
			saveOffsetsFile();
		});

		var resetBtn = new FlxButton(10, 444, "Reset Defaults", function()
		{
			resetToDefault();
		});

		var backBtn = new FlxButton(105, 444, "Exit (ESC)", function()
		{
			exitState();
		});

		var goOffsetBtn = new FlxButton(200, 444, "Offset Editor", function()
		{
			FlxG.switchState(new AnimationDebug(charData.name, true));
		});

		// Add dropdowns last so popups draw over controls below them
		atlasDropDown = new FlxUIDropDownMenu(10, 112, FlxUIDropDownMenu.makeStrIdLabelArray(["sparrow", "packer"], true), function(val:String)
		{
			charData.atlasType = val == "1" ? "packer" : "sparrow";
			rebuildCharacterSprite();
		});
		atlasDropDown.selectedLabel = charData.atlasType;

		charDropDown = new FlxUIDropDownMenu(10, 22, FlxUIDropDownMenu.makeStrIdLabelArray(characters, true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < characters.length)
			{
				daChar = characters[idx];
				charData = EditorData.getDefaultCharacterData(daChar);
				curAnimIndex = 0;
				rebuildCharacterSprite();
				syncUIFromData();
				updateHealthPreview();
				updateCamPointer();
				refreshAnimListUI();
				setStatus("Loaded preset: " + daChar);
			}
		});
		charDropDown.selectedLabel = daChar;

		tab.add(presetLabel);
		tab.add(nameLabel);
		tab.add(nameInput);
		tab.add(imgLabel);
		tab.add(imageInput);
		tab.add(reloadBtn);
		tab.add(atlasLabel);
		tab.add(iconLabel);
		tab.add(iconInput);
		tab.add(scaleLabel);
		tab.add(scaleStepper);
		tab.add(singLabel);
		tab.add(singDurStepper);
		tab.add(posXLabel);
		tab.add(posXStepper);
		tab.add(posYLabel);
		tab.add(posYStepper);
		tab.add(camXLabel);
		tab.add(camXStepper);
		tab.add(camYLabel);
		tab.add(camYStepper);
		tab.add(colLabel);
		tab.add(colorRStepper);
		tab.add(colorGStepper);
		tab.add(colorBStepper);
		tab.add(flipXCheck);
		tab.add(noAACheck);
		tab.add(isPlayerCheck);
		tab.add(ghostCheck);
		tab.add(camMarkerCheck);
		tab.add(bgToggleBtn);
		tab.add(saveJsonBtn);
		tab.add(loadJsonBtn);
		tab.add(resetBtn);
		tab.add(saveOffBtn);
		tab.add(backBtn);
		tab.add(goOffsetBtn);
		tab.add(atlasDropDown);
		tab.add(charDropDown);

		UI_box.addGroup(tab);
	}

	function addAnimationsTab():Void
	{
		var tab = new FlxUI(null, UI_box);
		tab.name = "Animations";

		var selectLabel = new FlxText(10, 6, 0, "Select Animation:");

		var nameLabel = new FlxText(10, 56, 0, "Anim Name (e.g. idle, singLEFT):");
		animNameInput = new FlxUIInputText(10, 72, 280, "", 10);
		inputTexts.push(animNameInput);

		var prefixLabel = new FlxText(10, 100, 0, "XML / Packer Prefix:");
		animPrefixInput = new FlxUIInputText(10, 116, 280, "", 10);
		inputTexts.push(animPrefixInput);

		var indicesLabel = new FlxText(10, 144, 0, "Indices (comma-sep, optional):");
		animIndicesInput = new FlxUIInputText(10, 160, 280, "", 10);
		inputTexts.push(animIndicesInput);

		var fpsLabel = new FlxText(10, 192, 0, "FPS:");
		animFpsStepper = new FlxUINumericStepper(10, 208, 1, 24, 1, 60, 0);
		animFpsStepper.name = 'anim_fps';

		animLoopCheck = new FlxUICheckBox(120, 208, null, null, "Loop Animation", 150);
		animLoopCheck.checked = false;

		var offXLabel = new FlxText(10, 242, 0, "Offset X:");
		animOffXStepper = new FlxUINumericStepper(10, 258, 1, 0, -2000, 2000, 0);
		animOffXStepper.name = 'anim_off_x';

		var offYLabel = new FlxText(155, 242, 0, "Offset Y:");
		animOffYStepper = new FlxUINumericStepper(155, 258, 1, 0, -2000, 2000, 0);
		animOffYStepper.name = 'anim_off_y';

		var addUpdateBtn = new FlxButton(10, 294, "Add / Update", function()
		{
			addOrUpdateCurrentAnimation();
		});

		var removeBtn = new FlxButton(105, 294, "Remove", function()
		{
			removeCurrentAnimation();
		});

		var playBtn = new FlxButton(200, 294, "Play (Space)", function()
		{
			playSelectedAnimation();
		});

		var setGhostBtn = new FlxButton(10, 326, "Set Ghost", function()
		{
			var cur = getSelectedAnim();
			if (cur != null)
			{
				ghostAnimName = cur.anim;
				playGhostAnimation();
				setStatus("Ghost anim: " + ghostAnimName);
			}
		});

		var resetOffBtn = new FlxButton(105, 326, "Reset Offset", function()
		{
			var cur = getSelectedAnim();
			if (cur != null)
			{
				cur.offsets = [0, 0];
				animOffsets.set(cur.anim, [0, 0]);
				syncAnimFields();
				playSelectedAnimation();
				playGhostAnimation();
				refreshAnimListUI();
			}
		});

		var tipText = new FlxText(10, 366, 280,
			"Tips:\n- Drag character on screen to tweak offsets\n- Arrows nudge +/-1 px (Shift +/-10 px)\n- Leave Indices blank for normal prefix anims\n- Use 'Save JSON' in Character tab to export",
			12);
		tipText.color = 0xFFDDDDDD;

		animDropDown = new FlxUIDropDownMenu(10, 22, FlxUIDropDownMenu.makeStrIdLabelArray([""], true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < charData.animations.length)
			{
				curAnimIndex = idx;
				syncAnimFields();
				playSelectedAnimation();
				refreshAnimListUI();
			}
		});

		tab.add(selectLabel);
		tab.add(nameLabel);
		tab.add(animNameInput);
		tab.add(prefixLabel);
		tab.add(animPrefixInput);
		tab.add(indicesLabel);
		tab.add(animIndicesInput);
		tab.add(fpsLabel);
		tab.add(animFpsStepper);
		tab.add(animLoopCheck);
		tab.add(offXLabel);
		tab.add(animOffXStepper);
		tab.add(offYLabel);
		tab.add(animOffYStepper);
		tab.add(addUpdateBtn);
		tab.add(removeBtn);
		tab.add(playBtn);
		tab.add(setGhostBtn);
		tab.add(resetOffBtn);
		tab.add(tipText);
		tab.add(animDropDown);

		UI_box.addGroup(tab);
	}

	function rebuildCharacterSprite():Void
	{
		animOffsets = new Map<String, Array<Int>>();
		var frames = EditorData.loadCharacterFrames(charData.image, charData.atlasType);

		if (frames == null)
		{
			previewChar.makeGraphic(150, 200, 0xFFFF00FF);
			ghostChar.makeGraphic(150, 200, 0x88FF00FF);
			setStatus("Image/Atlas not found: " + charData.image);
			refreshAnimDropdown();
			refreshAnimListUI();
			return;
		}

		// Each sprite gets its own FlxAtlasFrames instance via reload helper
		var ghostFrames = EditorData.loadCharacterFrames(charData.image, charData.atlasType);
		previewChar.frames = frames;
		ghostChar.frames = ghostFrames != null ? ghostFrames : frames;

		for (a in charData.animations)
		{
			var fps = a.fps > 0 ? a.fps : 24;
			if (a.indices != null && a.indices.length > 0)
			{
				previewChar.animation.addByIndices(a.anim, a.name, a.indices, "", fps, a.loop);
				ghostChar.animation.addByIndices(a.anim, a.name, a.indices, "", fps, a.loop);
			}
			else
			{
				previewChar.animation.addByPrefix(a.anim, a.name, fps, a.loop);
				ghostChar.animation.addByPrefix(a.anim, a.name, fps, a.loop);
			}

			var ox = (a.offsets != null && a.offsets.length >= 2) ? a.offsets[0] : 0;
			var oy = (a.offsets != null && a.offsets.length >= 2) ? a.offsets[1] : 0;
			animOffsets.set(a.anim, [ox, oy]);
		}

		applyVisualFlags();

		// Choose default ghost animation
		if (previewChar.animation.getByName('idle') != null)
			ghostAnimName = 'idle';
		else if (previewChar.animation.getByName('danceRight') != null)
			ghostAnimName = 'danceRight';
		else if (charData.animations.length > 0)
			ghostAnimName = charData.animations[0].anim;

		if (curAnimIndex >= charData.animations.length)
			curAnimIndex = 0;

		playGhostAnimation();
		playSelectedAnimation();
		refreshAnimDropdown();
		syncAnimFields();
		refreshAnimListUI();
		updateCamPointer();
	}

	function applyVisualFlags():Void
	{
		var s = charData.scale > 0 ? charData.scale : 1;
		previewChar.scale.set(s, s);
		previewChar.updateHitbox();
		ghostChar.scale.set(s, s);
		ghostChar.updateHitbox();

		var effectiveFlip = isPlayerPreview ? !charData.flipX : charData.flipX;
		previewChar.flipX = effectiveFlip;
		ghostChar.flipX = effectiveFlip;

		var useAA = !charData.noAntialiasing && FlxG.save.data.antialiasing;
		previewChar.antialiasing = useAA;
		ghostChar.antialiasing = useAA;

		var px = basePos.x + charData.position[0];
		var py = basePos.y + charData.position[1];
		previewChar.setPosition(px, py);
		ghostChar.setPosition(px, py);
	}

	function getSelectedAnim():CharacterAnimData
	{
		if (charData.animations.length == 0)
			return null;
		if (curAnimIndex < 0)
			curAnimIndex = 0;
		if (curAnimIndex >= charData.animations.length)
			curAnimIndex = charData.animations.length - 1;
		return charData.animations[curAnimIndex];
	}

	function playSelectedAnimation():Void
	{
		var cur = getSelectedAnim();
		if (cur == null)
			return;
		if (previewChar.animation.getByName(cur.anim) != null)
		{
			previewChar.animation.play(cur.anim, true);
			var off = animOffsets.get(cur.anim);
			if (off != null)
				previewChar.offset.set(off[0], off[1]);
			else
				previewChar.offset.set(0, 0);
		}
	}

	function playGhostAnimation():Void
	{
		ghostChar.visible = showGhost;
		if (ghostChar.animation.getByName(ghostAnimName) != null)
		{
			ghostChar.animation.play(ghostAnimName, true);
			var off = animOffsets.get(ghostAnimName);
			if (off != null)
				ghostChar.offset.set(off[0], off[1]);
			else
				ghostChar.offset.set(0, 0);
		}
	}

	function addOrUpdateCurrentAnimation():Void
	{
		var aName = animNameInput.text.trim();
		var prefix = animPrefixInput.text.trim();
		if (aName.length == 0 || prefix.length == 0)
		{
			setStatus("Enter both Anim Name and Prefix!");
			return;
		}
		var indices = EditorData.parseIndices(animIndicesInput.text);
		var fps = Std.int(Math.max(1, animFpsStepper.value));
		var loop = animLoopCheck.checked;
		var ox = Std.int(animOffXStepper.value);
		var oy = Std.int(animOffYStepper.value);

		var foundIdx:Int = -1;
		for (i in 0...charData.animations.length)
		{
			if (charData.animations[i].anim == aName)
			{
				foundIdx = i;
				break;
			}
		}

		var entry:CharacterAnimData = {
			anim: aName,
			name: prefix,
			fps: fps,
			loop: loop,
			indices: indices,
			offsets: [ox, oy]
		};

		if (foundIdx >= 0)
		{
			charData.animations[foundIdx] = entry;
			curAnimIndex = foundIdx;
			setStatus("Updated anim: " + aName);
		}
		else
		{
			charData.animations.push(entry);
			curAnimIndex = charData.animations.length - 1;
			setStatus("Added anim: " + aName);
		}

		rebuildCharacterSprite();
	}

	function removeCurrentAnimation():Void
	{
		if (charData.animations.length == 0)
			return;
		var removed = charData.animations[curAnimIndex].anim;
		charData.animations.splice(curAnimIndex, 1);
		if (curAnimIndex >= charData.animations.length)
			curAnimIndex = Math.floor(Math.max(0, charData.animations.length - 1));
		rebuildCharacterSprite();
		setStatus("Removed anim: " + removed);
	}

	function syncUIFromData():Void
	{
		if (nameInput != null)
			nameInput.text = charData.name;
		if (imageInput != null)
			imageInput.text = charData.image;
		if (iconInput != null)
			iconInput.text = charData.healthIcon;
		if (atlasDropDown != null)
			atlasDropDown.selectedLabel = charData.atlasType;
		if (scaleStepper != null)
			scaleStepper.value = charData.scale;
		if (singDurStepper != null)
			singDurStepper.value = charData.singDuration;
		if (posXStepper != null)
			posXStepper.value = charData.position[0];
		if (posYStepper != null)
			posYStepper.value = charData.position[1];
		if (camXStepper != null)
			camXStepper.value = charData.cameraPosition[0];
		if (camYStepper != null)
			camYStepper.value = charData.cameraPosition[1];
		if (colorRStepper != null)
			colorRStepper.value = charData.healthbarColors[0];
		if (colorGStepper != null)
			colorGStepper.value = charData.healthbarColors[1];
		if (colorBStepper != null)
			colorBStepper.value = charData.healthbarColors[2];
		if (flipXCheck != null)
			flipXCheck.checked = charData.flipX;
		if (noAACheck != null)
			noAACheck.checked = charData.noAntialiasing;
		syncAnimFields();
	}

	function syncAnimFields():Void
	{
		var cur = getSelectedAnim();
		if (cur == null)
			return;
		if (animNameInput != null)
			animNameInput.text = cur.anim;
		if (animPrefixInput != null)
			animPrefixInput.text = cur.name;
		if (animIndicesInput != null)
			animIndicesInput.text = (cur.indices != null && cur.indices.length > 0) ? cur.indices.join(",") : "";
		if (animFpsStepper != null)
			animFpsStepper.value = cur.fps;
		if (animLoopCheck != null)
			animLoopCheck.checked = cur.loop;
		if (animOffXStepper != null)
			animOffXStepper.value = cur.offsets[0];
		if (animOffYStepper != null)
			animOffYStepper.value = cur.offsets[1];
		if (animDropDown != null)
			animDropDown.selectedLabel = cur.anim;
	}

	function refreshAnimDropdown():Void
	{
		if (animDropDown == null)
			return;
		var names:Array<String> = [];
		for (a in charData.animations)
			names.push(a.anim);
		if (names.length == 0)
			names.push("");
		animDropDown.setData(FlxUIDropDownMenu.makeStrIdLabelArray(names, true));
		var cur = getSelectedAnim();
		if (cur != null)
			animDropDown.selectedLabel = cur.anim;
	}

	function refreshAnimListUI():Void
	{
		while (animListTexts.members.length > 0)
		{
			var t = animListTexts.members[0];
			t.destroy();
			animListTexts.remove(t, true);
		}
		for (i in 0...charData.animations.length)
		{
			var a = charData.animations[i];
			var prefix = (i == curAnimIndex) ? "> " : "  ";
			var txt = new FlxText(12, 14 + (i * 19), 0, prefix + a.anim + ": [" + a.offsets[0] + ", " + a.offsets[1] + "]", 14);
			txt.setFormat("VCR OSD Mono", 14, i == curAnimIndex ? FlxColor.YELLOW : FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
			txt.scrollFactor.set();
			txt.cameras = [camHUD];
			animListTexts.add(txt);
		}
	}

	function updateHealthPreview():Void
	{
		var r = Std.int(FlxMath.bound(charData.healthbarColors[0], 0, 255));
		var g = Std.int(FlxMath.bound(charData.healthbarColors[1], 0, 255));
		var b = Std.int(FlxMath.bound(charData.healthbarColors[2], 0, 255));
		healthBarPreview.color = FlxColor.fromRGB(r, g, b);

		var iconKey = charData.healthIcon.trim();
		if (iconKey.length > 0)
		{
			var lookup = (iconKey != 'bf-pixel' && iconKey != 'bf-old') ? iconKey.split('-')[0] : iconKey;
			var path = Paths.image('icons/icon-' + lookup);
			if (OpenFlAssets.exists(path, IMAGE))
			{
				iconPreview.changeIcon(iconKey);
				iconPreview.setGraphicSize(72, 72);
				iconPreview.updateHitbox();
			}
		}
	}

	function updateCamPointer():Void
	{
		camPointerH.visible = showCamPointer;
		camPointerV.visible = showCamPointer;
		var mid = previewChar.getMidpoint();
		var cx = mid.x + (isPlayerPreview ? -100 - charData.cameraPosition[0] : 150 + charData.cameraPosition[0]);
		var cy = mid.y - 100 + charData.cameraPosition[1];
		camPointerH.setPosition(cx - camPointerH.width / 2, cy - camPointerH.height / 2);
		camPointerV.setPosition(cx - camPointerV.width / 2, cy - camPointerV.height / 2);
	}

	function setStatus(msg:String):Void
	{
		if (statusText != null)
			statusText.text = msg;
		statusTimer = 3.5;
	}

	function addHelpText():Void
	{
		var txt = "Controls:\n"
			+ "W/S : Cycle Anim | Space : Replay\n"
			+ "Arrows : Offset x1 (Shift x10)\n"
			+ "Left-Drag : Drag Offset\n"
			+ "Right-Drag / I/J/K/L : Pan Cam\n"
			+ "Q/E / Wheel : Zoom | R : Reset Cam\n"
			+ "F : Flip | G : Ghost | C : Cam Marker\n"
			+ "Ctrl+S : Save JSON | F1 : Hide Help\n"
			+ "ESC : Exit";
		helpText = new FlxText(UI_box.x, 0, UI_box.width, txt, 12);
		helpText.setFormat("VCR OSD Mono", 12, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		helpText.y = FlxG.height - helpText.height - 10;
		helpText.scrollFactor.set();
		helpText.cameras = [camHUD];
		helpText.visible = showHelp;
		add(helpText);
	}

	function syncTextInputsToData():Void
	{
		if (nameInput != null && nameInput.text.trim().length > 0)
			charData.name = nameInput.text.trim();
		if (imageInput != null && imageInput.text.trim().length > 0)
			charData.image = imageInput.text.trim();
		if (iconInput != null && iconInput.text.trim().length > 0)
		{
			var newIcon = iconInput.text.trim();
			if (newIcon != charData.healthIcon)
			{
				charData.healthIcon = newIcon;
				updateHealthPreview();
			}
		}
	}

	function saveCharacterJson():Void
	{
		syncTextInputsToData();
		var jsonStr = Json.stringify(charData, null, "  ");
		if (jsonStr != null && jsonStr.length > 0)
		{
			_saveFile = new FileReference();
			_saveFile.addEventListener(Event.COMPLETE, onSaveComplete);
			_saveFile.addEventListener(Event.CANCEL, onSaveCancel);
			_saveFile.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
			_saveFile.save(jsonStr, charData.name + ".json");
		}
	}

	function saveOffsetsFile():Void
	{
		syncTextInputsToData();
		var out = "";
		for (a in charData.animations)
			out += a.anim + " " + a.offsets[0] + " " + a.offsets[1] + "\n";

		if (out.length > 0)
		{
			_saveFile = new FileReference();
			_saveFile.addEventListener(Event.COMPLETE, onSaveComplete);
			_saveFile.addEventListener(Event.CANCEL, onSaveCancel);
			_saveFile.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
			_saveFile.save(out.trim(), charData.name + "Offsets.txt");
		}
	}

	function loadCharacterJsonDialog():Void
	{
		_loadFile = new FileReference();
		_loadFile.addEventListener(Event.SELECT, onLoadSelect);
		_loadFile.addEventListener(Event.CANCEL, onLoadCancel);
		_loadFile.addEventListener(IOErrorEvent.IO_ERROR, onLoadError);
		_loadFile.browse([new FileFilter("Character JSON (*.json)", "*.json")]);
	}

	function onLoadSelect(_):Void
	{
		_loadFile.removeEventListener(Event.SELECT, onLoadSelect);
		_loadFile.addEventListener(Event.COMPLETE, onLoadComplete);
		_loadFile.load();
	}

	function onLoadComplete(_):Void
	{
		try
		{
			var raw = _loadFile.data.toString();
			var parsed = Json.parse(raw);
			charData = EditorData.normalizeCharacterData(parsed, daChar);
			daChar = charData.name;
			curAnimIndex = 0;
			rebuildCharacterSprite();
			syncUIFromData();
			updateHealthPreview();
			updateCamPointer();
			setStatus("Loaded JSON: " + charData.name);
		}
		catch (e:Dynamic)
		{
			setStatus("Invalid character JSON!");
		}
		cleanupLoadFile();
	}

	function onLoadCancel(_):Void cleanupLoadFile();

	function onLoadError(_):Void
	{
		setStatus("Error loading JSON file");
		cleanupLoadFile();
	}

	function cleanupLoadFile():Void
	{
		if (_loadFile == null)
			return;
		_loadFile.removeEventListener(Event.SELECT, onLoadSelect);
		_loadFile.removeEventListener(Event.COMPLETE, onLoadComplete);
		_loadFile.removeEventListener(Event.CANCEL, onLoadCancel);
		_loadFile.removeEventListener(IOErrorEvent.IO_ERROR, onLoadError);
		_loadFile = null;
	}

	function onSaveComplete(_):Void
	{
		setStatus("File saved successfully!");
		cleanupSaveFile();
	}

	function onSaveCancel(_):Void cleanupSaveFile();

	function onSaveError(_):Void
	{
		setStatus("Error saving file!");
		cleanupSaveFile();
	}

	function cleanupSaveFile():Void
	{
		if (_saveFile == null)
			return;
		_saveFile.removeEventListener(Event.COMPLETE, onSaveComplete);
		_saveFile.removeEventListener(Event.CANCEL, onSaveCancel);
		_saveFile.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_saveFile = null;
	}

	override function getEvent(id:String, sender:Dynamic, data:Dynamic, ?params:Array<Dynamic>)
	{
		if (id == FlxUINumericStepper.CHANGE_EVENT && (sender is FlxUINumericStepper))
		{
			var st:FlxUINumericStepper = cast sender;
			switch (st.name)
			{
				case 'char_scale':
					charData.scale = st.value;
					applyVisualFlags();
					updateCamPointer();
				case 'char_sing':
					charData.singDuration = st.value;
				case 'pos_x':
					charData.position[0] = st.value;
					applyVisualFlags();
					updateCamPointer();
				case 'pos_y':
					charData.position[1] = st.value;
					applyVisualFlags();
					updateCamPointer();
				case 'cam_x':
					charData.cameraPosition[0] = st.value;
					updateCamPointer();
				case 'cam_y':
					charData.cameraPosition[1] = st.value;
					updateCamPointer();
				case 'col_r':
					charData.healthbarColors[0] = Std.int(st.value);
					updateHealthPreview();
				case 'col_g':
					charData.healthbarColors[1] = Std.int(st.value);
					updateHealthPreview();
				case 'col_b':
					charData.healthbarColors[2] = Std.int(st.value);
					updateHealthPreview();
				case 'anim_off_x':
					var cur = getSelectedAnim();
					if (cur != null)
					{
						cur.offsets[0] = Std.int(st.value);
						animOffsets.set(cur.anim, cur.offsets.copy());
						playSelectedAnimation();
						if (cur.anim == ghostAnimName)
							playGhostAnimation();
						refreshAnimListUI();
					}
				case 'anim_off_y':
					var cur = getSelectedAnim();
					if (cur != null)
					{
						cur.offsets[1] = Std.int(st.value);
						animOffsets.set(cur.anim, cur.offsets.copy());
						playSelectedAnimation();
						if (cur.anim == ghostAnimName)
							playGhostAnimation();
						refreshAnimListUI();
					}
			}
		}
	}

	function isTyping():Bool
	{
		for (inp in inputTexts)
		{
			if (inp != null && inp.hasFocus)
				return true;
		}
		return false;
	}

	function isMouseOverUI():Bool
	{
		var sp = FlxG.mouse.getScreenPosition(camHUD);
		return sp.x >= UI_box.x && sp.x <= UI_box.x + UI_box.width && sp.y >= UI_box.y && sp.y <= UI_box.y + UI_box.height + 24;
	}

	function exitState():Void
	{
		if (!fromEditors && PlayState.SONG != null)
		{
			FlxG.mouse.visible = false;
			FlxG.switchState(new PlayState());
		}
		else
		{
			FlxG.switchState(new EditorsMenuState());
		}
	}

	override function update(elapsed:Float)
	{
		if (statusTimer > 0)
		{
			statusTimer -= elapsed;
			if (statusTimer <= 0 && statusText != null)
				statusText.text = "";
		}

		syncTextInputsToData();

		if (headerText != null)
			headerText.text = charData.name + "  |  Zoom: " + HelperFunctions.truncateFloat(camGame.zoom, 2);

		var typing = isTyping();
		var overUI = isMouseOverUI();

		// Zoom with mouse wheel
		if (!overUI && FlxG.mouse.wheel != 0)
			camGame.zoom = FlxMath.bound(camGame.zoom + FlxG.mouse.wheel * 0.1, 0.2, 4.0);

		// Left-drag to adjust current animation offset
		if (!overUI && !typing && FlxG.mouse.justPressed && getSelectedAnim() != null)
		{
			dragging = true;
			var sp = FlxG.mouse.getScreenPosition(camHUD);
			dragStartMouse.set(sp.x, sp.y);
			var cur = getSelectedAnim();
			dragStartOffset.set(cur.offsets[0], cur.offsets[1]);
		}
		if (dragging)
		{
			if (FlxG.mouse.pressed && getSelectedAnim() != null)
			{
				var sp = FlxG.mouse.getScreenPosition(camHUD);
				var dx = (sp.x - dragStartMouse.x) / camGame.zoom;
				var dy = (sp.y - dragStartMouse.y) / camGame.zoom;
				var cur = getSelectedAnim();
				cur.offsets[0] = Math.round(dragStartOffset.x - dx);
				cur.offsets[1] = Math.round(dragStartOffset.y - dy);
				animOffsets.set(cur.anim, cur.offsets.copy());
				animOffXStepper.value = cur.offsets[0];
				animOffYStepper.value = cur.offsets[1];
				playSelectedAnimation();
				if (cur.anim == ghostAnimName)
					playGhostAnimation();
				refreshAnimListUI();
			}
			else
			{
				dragging = false;
			}
		}

		// Right-drag to pan camera
		if (!overUI && FlxG.mouse.justPressedRight)
		{
			panning = true;
			var sp = FlxG.mouse.getScreenPosition(camHUD);
			panStartMouse.set(sp.x, sp.y);
			panStartCam.set(camFollow.x, camFollow.y);
		}
		if (panning)
		{
			if (FlxG.mouse.pressedRight)
			{
				var sp = FlxG.mouse.getScreenPosition(camHUD);
				camFollow.setPosition(panStartCam.x - (sp.x - panStartMouse.x) / camGame.zoom, panStartCam.y - (sp.y - panStartMouse.y) / camGame.zoom);
			}
			else
			{
				panning = false;
			}
		}

		if (FlxG.keys.justPressed.ESCAPE)
		{
			exitState();
			return;
		}

		if (FlxG.keys.justPressed.F1)
		{
			showHelp = !showHelp;
			FlxG.save.data.showHelp = showHelp;
			helpText.visible = showHelp;
		}

		if (!typing)
		{
			if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S)
			{
				saveCharacterJson();
			}

			if (FlxG.keys.justPressed.E)
				camGame.zoom = FlxMath.bound(camGame.zoom + 0.15, 0.2, 4.0);
			if (FlxG.keys.justPressed.Q)
				camGame.zoom = FlxMath.bound(camGame.zoom - 0.15, 0.2, 4.0);
			if (FlxG.keys.justPressed.R)
			{
				camGame.zoom = 1.0;
				camFollow.setPosition(640, 360);
			}

			if (FlxG.keys.justPressed.F)
			{
				charData.flipX = !charData.flipX;
				flipXCheck.checked = charData.flipX;
				applyVisualFlags();
			}
			if (FlxG.keys.justPressed.G)
			{
				showGhost = !showGhost;
				ghostCheck.checked = showGhost;
				ghostChar.visible = showGhost;
			}
			if (FlxG.keys.justPressed.C)
			{
				showCamPointer = !showCamPointer;
				camMarkerCheck.checked = showCamPointer;
				updateCamPointer();
			}

			var panSpeed:Float = FlxG.keys.pressed.SHIFT ? 650 : 300;
			var vx:Float = 0;
			var vy:Float = 0;
			if (FlxG.keys.pressed.I)
				vy = -panSpeed;
			else if (FlxG.keys.pressed.K)
				vy = panSpeed;
			if (FlxG.keys.pressed.J)
				vx = -panSpeed;
			else if (FlxG.keys.pressed.L)
				vx = panSpeed;
			camFollow.velocity.set(vx, vy);

			if (charData.animations.length > 0)
			{
				if (FlxG.keys.justPressed.W)
				{
					curAnimIndex = (curAnimIndex - 1 + charData.animations.length) % charData.animations.length;
					syncAnimFields();
					playSelectedAnimation();
					refreshAnimListUI();
				}
				if (FlxG.keys.justPressed.S && !FlxG.keys.pressed.CONTROL)
				{
					curAnimIndex = (curAnimIndex + 1) % charData.animations.length;
					syncAnimFields();
					playSelectedAnimation();
					refreshAnimListUI();
				}
				if (FlxG.keys.justPressed.SPACE)
					playSelectedAnimation();

				var upP = FlxG.keys.justPressed.UP;
				var downP = FlxG.keys.justPressed.DOWN;
				var leftP = FlxG.keys.justPressed.LEFT;
				var rightP = FlxG.keys.justPressed.RIGHT;

				if (upP || downP || leftP || rightP)
				{
					var mult = FlxG.keys.pressed.SHIFT ? 10 : 1;
					var cur = getSelectedAnim();
					if (cur != null)
					{
						if (upP)
							cur.offsets[1] += mult;
						if (downP)
							cur.offsets[1] -= mult;
						if (leftP)
							cur.offsets[0] += mult;
						if (rightP)
							cur.offsets[0] -= mult;

						animOffsets.set(cur.anim, cur.offsets.copy());
						animOffXStepper.value = cur.offsets[0];
						animOffYStepper.value = cur.offsets[1];
						playSelectedAnimation();
						if (cur.anim == ghostAnimName)
							playGhostAnimation();
						refreshAnimListUI();
					}
				}
			}
		}
		else
		{
			camFollow.velocity.set(0, 0);
		}

		super.update(elapsed);
	}
}
