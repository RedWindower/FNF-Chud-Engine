package;

import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.FlxCamera;
import flixel.addons.ui.FlxUIDropDownMenu;
import flixel.addons.ui.FlxUIDropDownMenu.FlxUIDropDownHeader;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import haxe.Json;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.net.FileReference;
import openfl.utils.Assets;
import sys.io.File;
import sys.FileSystem;

using StringTools;

class OffsetEditorState extends MusicBeatState
{
	var char:Character;
	var ghostChar:Character;
	var textAnim:FlxText;
	var dumbTexts:FlxTypedGroup<FlxText>;
	var infoText:FlxText;

	var animList:Array<String> = [];
	var curAnim:Int = 0;

	var charList:Array<String> = [];
	var curCharIndex:Int = 0;
	var characterDropdown:FlxUIDropDownMenu;
	var loadingCharacter:Bool = false;
	var disposed:Bool = false;

	var stageList:Array<String> = ['stage', 'spooky', 'philly', 'limo', 'mall', 'mallEvil', 'school', 'schoolEvil'];
	var curStageIndex:Int = 0;

	var isPlayer:Bool = false;
	var daAnim:String = 'spooky';
	var curStage:String = 'stage';

	var stageGroup:FlxTypedGroup<FlxSprite>;
	var stageX:Float = 100;
	var stageY:Float = 100;

	var camGame:FlxCamera;
	var camHUD:FlxCamera;
	var camFollow:FlxObject;

	var listPanel:FlxSprite;
	var infoPanel:FlxSprite;
	var statusText:FlxText;
	var statusTimer:Float = 0;
	var originCross:Array<FlxSprite> = [];
	var showGhost:Bool = true;
	var ghostMatchesAnim:Bool = false;
	var showOrigin:Bool = true;
	var loopAnim:Bool = false;
	var dragAccX:Float = 0;
	var dragAccY:Float = 0;
	var dirty:Bool = false;
	var undoStack:Array<{anim:String, x:Float, y:Float}> = [];
	var offsetClipboard:Array<Float> = null;
	var origOffsets:Map<String, Array<Float>> = new Map<String, Array<Float>>();
	var listScroll:Int = 0;
	var returnData:Dynamic;
	var returnID:String;
	var jsonFile:FileReference;
	var pendingJsonData:Dynamic;
	var discardAction:String;

	static inline var LIST_ROWS:Int = 30;
	static inline var ROW_H:Int = 20;

	public function new(?daAnim:String = 'spooky', ?curStage:String = 'stage', ?isPlayer:Bool = false, ?returnData:Dynamic, ?returnID:String)
	{
		super();
		this.daAnim = daAnim;
		this.curStage = curStage;
		this.isPlayer = isPlayer;
		this.returnData = returnData;
		this.returnID = returnID;
	}

	override function create()
	{
		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();

		FlxG.mouse.visible = true;

		camGame = new FlxCamera();
		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;

		FlxG.cameras.reset(camGame);
		FlxG.cameras.add(camHUD);
		FlxCamera.defaultCameras = [camGame];

		if (FileSystem.exists('assets/data/characterList.txt'))
		{
			charList = File.getContent('assets/data/characterList.txt').trim().split('\n');
			for (i in 0...charList.length)
				charList[i] = charList[i].trim();
		}
		else
		{
			charList = ['bf', 'dad', 'gf', 'spooky', 'pico', 'mom', 'parents-christmas', 'senpai', 'spirit'];
		}
		CharacterDefinition.addAvailableCharacters(charList);
		charList = charList.filter(function(name) return name.length > 0);
		if (charList.length == 0)
			charList = ['dad'];
		if (charList.indexOf(daAnim) < 0)
			charList.push(daAnim);

		curCharIndex = charList.indexOf(daAnim);
		if (curCharIndex < 0) curCharIndex = 0;

		curStageIndex = stageList.indexOf(curStage);
		if (curStageIndex < 0) curStageIndex = 0;

		stageGroup = new FlxTypedGroup<FlxSprite>();
		add(stageGroup);

		loadStage(stageList[curStageIndex]);

		dumbTexts = new FlxTypedGroup<FlxText>();

		listPanel = new FlxSprite(0, 0).makeGraphic(300, FlxG.height, 0xBB000000);
		listPanel.scrollFactor.set();
		listPanel.cameras = [camHUD];
		add(listPanel);

		infoPanel = new FlxSprite(FlxG.width - 380, 0).makeGraphic(380, 450, 0xBB000000);
		infoPanel.scrollFactor.set();
		infoPanel.cameras = [camHUD];
		add(infoPanel);

		for (i in 0...2)
		{
			var cross = new FlxSprite().makeGraphic(i == 0 ? 2000 : 2, i == 0 ? 2 : 2000, 0x88FF4466);
			cross.cameras = [camGame];
			originCross.push(cross);
			add(cross);
		}

		dumbTexts.cameras = [camHUD];
		add(dumbTexts);

		textAnim = new FlxText(310, 16, 0, "", 28);
		textAnim.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		textAnim.scrollFactor.set();
		textAnim.cameras = [camHUD];
		add(textAnim);

		infoText = new FlxText(FlxG.width - 370, 60, 360, "", 14);
		infoText.setFormat(Paths.font("vcr.ttf"), 14, 0xFFFFE066, LEFT, OUTLINE, FlxColor.BLACK);
		infoText.scrollFactor.set();
		infoText.cameras = [camHUD];
		add(infoText);

		statusText = new FlxText(310, FlxG.height - 40, 700, "", 22);
		statusText.setFormat(Paths.font("vcr.ttf"), 22, FlxColor.LIME, LEFT, OUTLINE, FlxColor.BLACK);
		statusText.scrollFactor.set();
		statusText.cameras = [camHUD];
		statusText.alpha = 0;
		add(statusText);

		camFollow = new FlxObject(0, 0, 2, 2);
		camFollow.screenCenter();
		add(camFollow);
		FlxG.camera.follow(camFollow);

		if (!loadCharacter('dad'))
			throw "The offset editor could not load its default character.";
		characterDropdown = new FlxUIDropDownMenu(FlxG.width - 370, 20,
			FlxUIDropDownMenu.makeStrIdLabelArray(charList), selectCharacter, new FlxUIDropDownHeader(350));
		characterDropdown.scrollFactor.set();
		characterDropdown.cameras = [camHUD];
		characterDropdown.selectedLabel = daAnim;
		add(characterDropdown);
		var initialCharacter = charList[curCharIndex];
		if (initialCharacter != daAnim)
			selectCharacter(initialCharacter);

		super.create();
	}

	function showStatus(msg:String, color:Int = FlxColor.LIME):Void
	{
		statusText.text = msg;
		statusText.color = color;
		statusText.alpha = 1;
		statusTimer = 2.5;
	}

	function loadStage(stageName:String)
	{
		curStage = stageName;
		stageGroup.clear();

		stageX = isPlayer ? 770 : 100;
		stageY = 100;

		switch (stageName)
		{
			case 'spooky':
				var bg = new FlxSprite(-200, -100).loadGraphic(Paths.image('halloween_bg', 'week2'));
				stageGroup.add(bg);
			case 'philly':
				var bg = new FlxSprite(-100).loadGraphic(Paths.image('philly/sky', 'week3'));
				bg.scrollFactor.set(0.1, 0.1);
				stageGroup.add(bg);
				var city = new FlxSprite(-10).loadGraphic(Paths.image('philly/city', 'week3'));
				city.scrollFactor.set(0.3, 0.3);
				stageGroup.add(city);
				var street = new FlxSprite(-40, 50).loadGraphic(Paths.image('philly/street', 'week3'));
				stageGroup.add(street);
			case 'limo':
				stageY = isPlayer ? -120 : 100;
				var skyBG = new FlxSprite(-120, -50).loadGraphic(Paths.image('limo/limoSunset', 'week4'));
				skyBG.scrollFactor.set(0.1, 0.1);
				stageGroup.add(skyBG);
				var limo = new FlxSprite(-120, 550).loadGraphic(Paths.image('limo/limoDrive', 'week4'));
				stageGroup.add(limo);
			case 'mall':
				if (isPlayer) stageX += 200;
				var bg = new FlxSprite(-1000, -500).loadGraphic(Paths.image('christmas/bgWalls', 'week5'));
				bg.scrollFactor.set(0.2, 0.2);
				stageGroup.add(bg);
				var fgSnow = new FlxSprite(-600, 700).loadGraphic(Paths.image('christmas/fgSnow', 'week5'));
				stageGroup.add(fgSnow);
			case 'mallEvil':
				if (isPlayer) stageX += 200;
				var bg = new FlxSprite(-400, -500).loadGraphic(Paths.image('christmas/evilBG', 'week5'));
				bg.scrollFactor.set(0.2, 0.2);
				stageGroup.add(bg);
				var evilSnow = new FlxSprite(-200, 700).loadGraphic(Paths.image('christmas/evilSnow', 'week5'));
				stageGroup.add(evilSnow);
			case 'school':
				if (isPlayer) { stageX += 200; stageY += 220; }
				var bgSky = new FlxSprite().loadGraphic(Paths.image('weeb/weebSky', 'week6'));
				bgSky.setGraphicSize(Std.int(bgSky.width * 6));
				bgSky.updateHitbox();
				stageGroup.add(bgSky);
				var bgStreet = new FlxSprite(-200, 0).loadGraphic(Paths.image('weeb/weebStreet', 'week6'));
				bgStreet.setGraphicSize(Std.int(bgStreet.width * 6));
				bgStreet.updateHitbox();
				stageGroup.add(bgStreet);
			case 'schoolEvil':
				if (isPlayer) { stageX += 200; stageY += 220; }
				var bg = new FlxSprite(400, 200).loadGraphic(Paths.image('weeb/evilSchoolBG', 'week6'));
				bg.scale.set(6, 6);
				stageGroup.add(bg);
			default:
				var bg = new FlxSprite(-600, -200).loadGraphic(Paths.image('stageback'));
				bg.scrollFactor.set(0.9, 0.9);
				stageGroup.add(bg);
				var stageFront = new FlxSprite(-650, 600).loadGraphic(Paths.image('stagefront'));
				stageFront.setGraphicSize(Std.int(stageFront.width * 1.1));
				stageFront.updateHitbox();
				stageGroup.add(stageFront);
		}

		var savePath = 'assets/offsets/' + daAnim + '_' + curStage + '_offsets.txt';
		if (FileSystem.exists(savePath))
		{
			var lines = File.getContent(savePath).trim().split('\n');
			for (line in lines)
			{
				if (line.startsWith('STAGE_POS:'))
				{
					var coords = line.replace('STAGE_POS:', '').trim().split(' ');
					if (coords.length >= 2)
					{
						var xIdx = 0;
						var yIdx = 1;
						stageX = Std.parseFloat(coords[xIdx]);
						stageY = Std.parseFloat(coords[yIdx]);
					}
				}
			}
		}

		if (char != null)
		{
			char.setPosition(stageX, stageY);
			ghostChar.setPosition(stageX, stageY);
		}
	}

	function selectCharacter(charName:String):Void
	{
		if (loadingCharacter || jsonFile != null || charName == daAnim)
			return;
		if (!allowDiscard('select ' + charName))
		{
			characterDropdown.selectedLabel = daAnim;
			showStatus('Unsaved changes: select "' + charName + '" again to discard.', FlxColor.ORANGE);
			return;
		}
		if ((charName == 'samel' || charName == 'capbf') && Assets.getLibrary('weekSam') == null)
		{
			loadingCharacter = true;
			characterDropdown.active = false;
			camFollow.velocity.set();
			showStatus('Loading weekSam assets...');
			try
			{
				Assets.loadLibrary('weekSam').onComplete(function(_)
				{
					if (disposed)
						return;
					loadingCharacter = false;
					characterDropdown.active = true;
					switchCharacter(charName);
				}).onError(function(error)
				{
					if (!disposed)
						characterLoadFailed(charName, error);
				});
			}
			catch (error:Dynamic)
			{
				characterLoadFailed(charName, error);
			}
			return;
		}
		switchCharacter(charName);
	}

	function characterLoadFailed(name:String, error:Dynamic):Void
	{
		loadingCharacter = false;
		characterDropdown.active = true;
		characterDropdown.selectedLabel = daAnim;
		var message = 'Could not load "' + name + '": ' + Std.string(error);
		showStatus(message, FlxColor.RED);
		FlxG.log.warn(message);
	}

	function switchCharacter(name:String):Void
	{
		if (loadCharacter(name))
		{
			curCharIndex = charList.indexOf(name);
			loadStage(curStage);
			updateInfoText();
		}
		characterDropdown.selectedLabel = daAnim;
	}

	function loadCharacter(charName:String):Bool
	{
		var nextChar:Character = null;
		var nextGhost:Character = null;
		try
		{
			nextChar = new Character(stageX, stageY, charName, isPlayer, true);
			if (nextChar.curCharacter != charName || nextChar.animation.curAnim == null)
				throw 'The character has no valid starting animation.';
			nextGhost = new Character(stageX, stageY, charName, isPlayer, true);
		}
		catch (error:Dynamic)
		{
			if (nextChar != null)
				nextChar.destroy();
			if (nextGhost != null)
				nextGhost.destroy();
			var message = 'Could not load "' + charName + '": ' + Std.string(error);
			showStatus(message, FlxColor.RED);
			FlxG.log.warn(message);
			return false;
		}
		if (char != null)
		{
			remove(char);
			char.destroy();
		}
		if (ghostChar != null)
		{
			remove(ghostChar);
			ghostChar.destroy();
		}
		daAnim = charName;
		char = nextChar;
		ghostChar = nextGhost;
		ghostChar.alpha = 0.35;
		ghostChar.color = 0xFF8888FF;
		ghostChar.visible = showGhost;
		add(ghostChar);
		add(char);

		undoStack = [];
		dirty = false;
		curAnim = 0;
		listScroll = 0;

		if (listPanel != null)
		{
			buildAnimList();
			refreshList();
			updateInfoText();
		}
		return true;
	}

	function buildAnimList():Void
	{
		animList = [];
		origOffsets = new Map<String, Array<Float>>();
		var definedAnimations:Array<String> = null;
		if (char.customCharacter)
		{
			definedAnimations = [];
			var data = CharacterDefinition.readData(daAnim);
			var animations:Array<Dynamic> = cast data.animations;
			for (animation in animations)
				definedAnimations.push(animation.name);
		}
		for (anim => offsets in char.animOffsets)
		{
			if (char.animation.getByName(anim) == null)
				continue;
			if (definedAnimations != null && definedAnimations.indexOf(anim) < 0)
				continue;
			animList.push(anim);
			origOffsets.set(anim, [offsets[0], offsets[1]]);
		}
		animList.sort(function(a:String, b:String)
		{
			if (a == 'idle') return -1;
			if (b == 'idle') return 1;
			return a < b ? -1 : (a > b ? 1 : 0);
		});

		if (animList.length > 0)
			playCurrent();
	}

	function playCurrent():Void
	{
		if (animList.length == 0)
			return;
		char.playAnim(animList[curAnim], true);
		if (ghostMatchesAnim)
			ghostChar.playAnim(animList[curAnim], true);
		else if (ghostChar.animOffsets.exists('idle'))
			ghostChar.playAnim('idle', true);
	}

	function selectAnim(index:Int):Void
	{
		if (animList.length == 0)
			return;
		curAnim = (index + animList.length) % animList.length;
		playCurrent();
		refreshList();
	}

	function refreshList():Void
	{
		dumbTexts.forEach(function(text:FlxText)
		{
			text.destroy();
		});
		dumbTexts.clear();

		if (curAnim < listScroll)
			listScroll = curAnim;
		if (curAnim >= listScroll + LIST_ROWS)
			listScroll = curAnim - LIST_ROWS + 1;

		var title:FlxText = new FlxText(10, 8, 280, "ANIMATIONS (" + animList.length + ")", 16);
		title.setFormat(Paths.font("vcr.ttf"), 16, 0xFF66CCFF, LEFT, OUTLINE, FlxColor.BLACK);
		title.scrollFactor.set();
		title.cameras = [camHUD];
		dumbTexts.add(title);

		var last = Std.int(Math.min(animList.length, listScroll + LIST_ROWS));
		for (i in listScroll...last)
		{
			var anim = animList[i];
			var offsets = char.animOffsets.get(anim);
			var changed = origOffsets.exists(anim) && (origOffsets.get(anim)[0] != offsets[0] || origOffsets.get(anim)[1] != offsets[1]);
			var selected = (i == curAnim);
			var text:FlxText = new FlxText(10, 34 + ROW_H * (i - listScroll), 285,
				(selected ? "> " : "  ") + anim + ": [" + offsets[0] + ", " + offsets[1] + "]" + (changed ? " *" : ""), 14);
			text.setFormat(Paths.font("vcr.ttf"), 14, selected ? FlxColor.YELLOW : (changed ? 0xFF88FF88 : FlxColor.WHITE), LEFT, OUTLINE, FlxColor.BLACK);
			text.scrollFactor.set();
			text.cameras = [camHUD];
			dumbTexts.add(text);
		}

		if (animList.length > LIST_ROWS)
		{
			var more:FlxText = new FlxText(10, 34 + ROW_H * LIST_ROWS, 280, "(scroll with mouse wheel / W S)", 12);
			more.setFormat(Paths.font("vcr.ttf"), 12, 0xFF999999, LEFT, OUTLINE, FlxColor.BLACK);
			more.scrollFactor.set();
			more.cameras = [camHUD];
			dumbTexts.add(more);
		}
	}

	function updateInfoText():Void
	{
		infoText.text = 'CHARACTER: ' + daAnim + (isPlayer ? ' (player)' : ' (opponent)') + (dirty ? '  *unsaved*' : '') + '\n'
			+ 'STAGE: ' + curStage + '  POS (' + stageX + ', ' + stageY + ')\n'
			+ 'Zoom: ' + FlxMath.roundDecimal(FlxG.camera.zoom, 2) + '  Ghost: ' + (showGhost ? (ghostMatchesAnim ? 'same anim' : 'idle') : 'off')
			+ '  Loop: ' + (loopAnim ? 'on' : 'off') + '\n\n'
			+ 'CONTROLS\n'
			+ 'Arrows: nudge offset (Shift x10)\n'
			+ 'Left-drag: move offset with mouse\n'
			+ 'Right-drag / IJKL: pan   Wheel / U O: zoom\n'
			+ 'W/S, click list: pick anim  Space: replay\n'
			+ 'Dropdown: character  Z/X: stage  F: flip player\n'
			+ 'G: ghost mode  T: ghost on/off\n'
			+ 'B: origin cross  N: loop anim\n'
			+ 'R: reset anim  Shift+R: reset all\n'
			+ 'Ctrl+C / Ctrl+V: copy/paste offset\n'
			+ 'Ctrl+Z: undo  C: reset camera\n'
			+ 'Numpad 8/4/5/6: move stage pos\n'
			+ 'Ctrl+S: save   ESC: back';
	}

	override function update(elapsed:Float)
	{
		if (jsonFile != null || loadingCharacter || characterDropdown.dropPanel.visible)
		{
			camFollow.velocity.set();
			characterDropdown.active = jsonFile == null && !loadingCharacter;
			lastMouseX = FlxG.mouse.screenX;
			lastMouseY = FlxG.mouse.screenY;
			super.update(elapsed);
			return;
		}
		characterDropdown.active = true;
		if (animList.length > 0)
		{
			var fr = (char.animation.curAnim != null) ? (char.animation.curAnim.curFrame + 1) + '/' + char.animation.curAnim.numFrames : '-';
			textAnim.text = animList[curAnim] + '  (frame ' + fr + ')';

			if (loopAnim && char.animation.curAnim != null && char.animation.curAnim.finished)
				playCurrent();
		}

		if (statusTimer > 0)
		{
			statusTimer -= elapsed;
			if (statusTimer < 0.5)
				statusText.alpha = Math.max(0, statusTimer / 0.5);
		}

		var ctrl = FlxG.keys.pressed.CONTROL;

		// Camera: keys, wheel, right-drag
		if (FlxG.keys.pressed.I) camFollow.velocity.y = -250;
		else if (FlxG.keys.pressed.K) camFollow.velocity.y = 250;
		else camFollow.velocity.y = 0;

		if (FlxG.keys.pressed.J) camFollow.velocity.x = -250;
		else if (FlxG.keys.pressed.L) camFollow.velocity.x = 250;
		else camFollow.velocity.x = 0;

		var zoomed = false;
		if (FlxG.keys.pressed.U) { FlxG.camera.zoom += elapsed * 0.5; zoomed = true; }
		if (FlxG.keys.pressed.O) { FlxG.camera.zoom -= elapsed * 0.5; zoomed = true; }
		if (FlxG.mouse.wheel != 0 && FlxG.mouse.screenX > 300)
		{
			FlxG.camera.zoom += FlxG.mouse.wheel * 0.05;
			zoomed = true;
		}
		if (zoomed)
		{
			FlxG.camera.zoom = Math.max(0.1, Math.min(4, FlxG.camera.zoom));
			updateInfoText();
		}
		else if (FlxG.mouse.wheel != 0 && FlxG.mouse.screenX <= 300)
			selectAnim(curAnim - Std.int(FlxG.mouse.wheel));

		if (FlxG.keys.justPressed.C && !ctrl)
		{
			FlxG.camera.zoom = 1;
			camFollow.screenCenter();
			updateInfoText();
		}

		if (FlxG.mouse.pressedRight)
		{
			camFollow.x -= (FlxG.mouse.screenX - lastMouseX) / FlxG.camera.zoom;
			camFollow.y -= (FlxG.mouse.screenY - lastMouseY) / FlxG.camera.zoom;
		}

		// Left-drag on the stage adjusts the current animation's offset
		if (FlxG.mouse.justPressed && FlxG.mouse.screenX > 300 && FlxG.mouse.screenX < FlxG.width - 380)
		{
			dragAccX = 0;
			dragAccY = 0;
			dragging = true;
			dragStartOffsets = animList.length > 0 ? [char.animOffsets.get(animList[curAnim])[0], char.animOffsets.get(animList[curAnim])[1]] : null;
		}
		if (FlxG.mouse.justReleased)
		{
			if (dragging && dragStartOffsets != null)
			{
				var cur = char.animOffsets.get(animList[curAnim]);
				if (cur[0] != dragStartOffsets[0] || cur[1] != dragStartOffsets[1])
				{
					undoStack.push({anim: animList[curAnim], x: dragStartOffsets[0], y: dragStartOffsets[1]});
					dirty = true;
					updateInfoText();
				}
			}
			dragging = false;
		}
		if (dragging && FlxG.mouse.pressed && animList.length > 0)
		{
			dragAccX += (FlxG.mouse.screenX - lastMouseX) / FlxG.camera.zoom;
			dragAccY += (FlxG.mouse.screenY - lastMouseY) / FlxG.camera.zoom;
			var stepX = Std.int(dragAccX);
			var stepY = Std.int(dragAccY);
			if (stepX != 0 || stepY != 0)
			{
				var o = char.animOffsets.get(animList[curAnim]);
				o[0] -= stepX;
				o[1] -= stepY;
				dragAccX -= stepX;
				dragAccY -= stepY;
				refreshList();
				var keepFrame = char.animation.curAnim != null ? char.animation.curAnim.curFrame : 0;
				char.playAnim(animList[curAnim], true, false, keepFrame);
			}
		}

		// Click on the animation list
		if (FlxG.mouse.justPressed && FlxG.mouse.screenX < 300 && FlxG.mouse.screenY >= 34)
		{
			var row = Std.int((FlxG.mouse.screenY - 34) / ROW_H);
			if (row >= 0 && row < LIST_ROWS && listScroll + row < animList.length)
				selectAnim(listScroll + row);
		}

		lastMouseX = FlxG.mouse.screenX;
		lastMouseY = FlxG.mouse.screenY;

		if (FlxG.keys.justPressed.F && allowDiscard("F"))
		{
			isPlayer = !isPlayer;
			if (loadCharacter(daAnim))
				loadStage(curStage);
			else
				isPlayer = !isPlayer;
			updateInfoText();
		}

		if (FlxG.keys.justPressed.Z && !ctrl && allowDiscard("Z"))
		{
			curStageIndex = (curStageIndex - 1 < 0) ? stageList.length - 1 : curStageIndex - 1;
			loadStage(stageList[curStageIndex]);
			updateInfoText();
		}
		if (FlxG.keys.justPressed.X && allowDiscard("X"))
		{
			curStageIndex = (curStageIndex + 1 >= stageList.length) ? 0 : curStageIndex + 1;
			loadStage(stageList[curStageIndex]);
			updateInfoText();
		}

		if (FlxG.keys.justPressed.G)
		{
			ghostMatchesAnim = !ghostMatchesAnim;
			playCurrent();
			updateInfoText();
		}
		if (FlxG.keys.justPressed.T)
		{
			showGhost = !showGhost;
			ghostChar.visible = showGhost;
			updateInfoText();
		}
		if (FlxG.keys.justPressed.B)
		{
			showOrigin = !showOrigin;
		}
		if (FlxG.keys.justPressed.N)
		{
			loopAnim = !loopAnim;
			updateInfoText();
		}

		originCross[0].visible = originCross[1].visible = showOrigin;
		originCross[0].setPosition(stageX - 1000, stageY);
		originCross[1].setPosition(stageX, stageY - 1000);

		if (FlxG.keys.justPressed.W && animList.length > 0)
			selectAnim(curAnim - 1);
		if (FlxG.keys.justPressed.S && !ctrl && animList.length > 0)
			selectAnim(curAnim + 1);
		if (FlxG.keys.justPressed.SPACE && animList.length > 0)
			playCurrent();

		var multiplier:Int = FlxG.keys.pressed.SHIFT ? 10 : 1;
		var upP = FlxG.keys.justPressed.UP;
		var rightP = FlxG.keys.justPressed.RIGHT;
		var downP = FlxG.keys.justPressed.DOWN;
		var leftP = FlxG.keys.justPressed.LEFT;

		if ((upP || rightP || downP || leftP) && animList.length > 0)
		{
			var curName = animList[curAnim];
			var curOffsets = char.animOffsets.get(curName);
			undoStack.push({anim: curName, x: curOffsets[0], y: curOffsets[1]});
			if (upP) curOffsets[1] += 1 * multiplier;
			if (downP) curOffsets[1] -= 1 * multiplier;
			if (leftP) curOffsets[0] += 1 * multiplier;
			if (rightP) curOffsets[0] -= 1 * multiplier;

			dirty = true;
			refreshList();
			updateInfoText();
			char.playAnim(curName, true);
		}

		if (animList.length > 0)
		{
			var name = animList[curAnim];
			var offs = char.animOffsets.get(name);

			if (FlxG.keys.justPressed.R && !ctrl)
			{
				var orig = origOffsets.get(name);
				if (FlxG.keys.pressed.SHIFT)
				{
					for (a in animList)
					{
						var o = origOffsets.get(a);
						char.animOffsets.set(a, [o[0], o[1]]);
					}
					showStatus('Reset ALL offsets to loaded values', FlxColor.ORANGE);
				}
				else if (orig != null)
				{
					undoStack.push({anim: name, x: offs[0], y: offs[1]});
					char.animOffsets.set(name, [orig[0], orig[1]]);
					showStatus('Reset ' + name, FlxColor.ORANGE);
				}
				dirty = true;
				refreshList();
				updateInfoText();
				char.playAnim(name, true);
			}

			if (ctrl && FlxG.keys.justPressed.C)
			{
				offsetClipboard = [offs[0], offs[1]];
				showStatus('Copied offset of ' + name);
			}
			if (ctrl && FlxG.keys.justPressed.V && offsetClipboard != null)
			{
				undoStack.push({anim: name, x: offs[0], y: offs[1]});
				char.animOffsets.set(name, [offsetClipboard[0], offsetClipboard[1]]);
				dirty = true;
				refreshList();
				updateInfoText();
				char.playAnim(name, true);
				showStatus('Pasted offset onto ' + name);
			}
		}

		if (ctrl && FlxG.keys.justPressed.Z)
		{
			if (undoStack.length > 0)
			{
				var u = undoStack.pop();
				char.animOffsets.set(u.anim, [u.x, u.y]);
				dirty = true;
				var idx = animList.indexOf(u.anim);
				if (idx >= 0)
					curAnim = idx;
				refreshList();
				updateInfoText();
				playCurrent();
				showStatus('Undo (' + u.anim + ')');
			}
			else
				showStatus('Nothing to undo', FlxColor.ORANGE);
		}

		var stageMoved:Bool = false;
		if (FlxG.keys.justPressed.NUMPADEIGHT) { stageY -= 1 * multiplier; stageMoved = true; }
		if (FlxG.keys.justPressed.NUMPADFIVE) { stageY += 1 * multiplier; stageMoved = true; }
		if (FlxG.keys.justPressed.NUMPADFOUR) { stageX -= 1 * multiplier; stageMoved = true; }
		if (FlxG.keys.justPressed.NUMPADSIX) { stageX += 1 * multiplier; stageMoved = true; }

		if (stageMoved)
		{
			char.setPosition(stageX, stageY);
			ghostChar.setPosition(stageX, stageY);
			dirty = true;
			updateInfoText();
		}

		if (ctrl && FlxG.keys.justPressed.S)
		{
			saveOffsets();
		}

		if (FlxG.keys.justPressed.ESCAPE && allowDiscard("ESC"))
		{
			FlxG.mouse.visible = false;
			FlxG.camera.zoom = 1;
			if (returnData != null)
				FlxG.switchState(new CharacterEditorState(returnData, returnID));
			else
				FlxG.switchState(new PlayState());
		}

		super.update(elapsed);
	}

	var lastMouseX:Float = 0;
	var lastMouseY:Float = 0;
	var dragging:Bool = false;
	var dragStartOffsets:Array<Float> = null;

	function allowDiscard(action:String):Bool
	{
		if (!dirty)
			return true;
		if (discardAction == action && statusTimer > 0)
		{
			discardAction = null;
			return true;
		}
		discardAction = action;
		showStatus('Unsaved changes: press ' + action + ' again to continue.', FlxColor.ORANGE);
		return false;
	}

	function saveOffsets():Void
	{
		if (Assets.exists(Paths.json("characters/" + daAnim, "shared")))
		{
			saveJsonOffsets();
			return;
		}

		try
		{
			if (!FileSystem.exists('assets/offsets'))
				FileSystem.createDirectory('assets/offsets');

			var animData:String = "";
			for (anim => offsets in char.animOffsets)
				animData += anim + " " + offsets[0] + " " + offsets[1] + "\n";
			File.saveContent('assets/offsets/' + daAnim + 'Offsets.txt', animData.trim());

			var stageData:String = "STAGE_POS: " + stageX + " " + stageY + "\n";
			File.saveContent('assets/offsets/' + daAnim + '_' + curStage + '_offsets.txt', stageData.trim());

			for (anim => offsets in char.animOffsets)
				origOffsets.set(anim, [offsets[0], offsets[1]]);
			dirty = false;
			refreshList();
			updateInfoText();

			FlxG.sound.play(Paths.sound('confirmMenu'));
			showStatus('SAVED to assets/offsets/' + daAnim + 'Offsets.txt & ' + daAnim + '_' + curStage + '_offsets.txt');
		}
		catch (e:Dynamic)
		{
			showStatus('Could not save offsets: ' + Std.string(e), FlxColor.RED);
			FlxG.log.warn('Could not save offsets: ' + Std.string(e));
		}
	}

	function saveJsonOffsets():Void
	{
		try
		{
			var validation = CharacterDefinition.load(daAnim);
			if (validation == null)
				throw "Character JSON is invalid; offsets were not saved.";
			validation.destroy();
			var data = CharacterDefinition.readData(daAnim);
			var animations:Array<Dynamic> = cast data.animations;
			for (anim in animations)
			{
				var offsets = char.animOffsets.get(anim.name);
				if (offsets == null)
					throw 'Missing offsets for animation "' + anim.name + '".';
				anim.offsets = [offsets[0], offsets[1]];
			}
			pendingJsonData = data;
			jsonFile = new FileReference();
			jsonFile.addEventListener(Event.COMPLETE, onJsonSaved);
			jsonFile.addEventListener(Event.CANCEL, onJsonCancelled);
			jsonFile.addEventListener(IOErrorEvent.IO_ERROR, onJsonError);
			jsonFile.save(Json.stringify(data, null, "  "), daAnim + ".json");
		}
		catch (e:Dynamic)
		{
			if (jsonFile != null)
				clearJsonFile();
			showStatus("Could not save JSON offsets: " + Std.string(e), FlxColor.RED);
			FlxG.log.warn("Could not save JSON offsets: " + Std.string(e));
		}
	}

	function onJsonSaved(_:Event):Void
	{
		clearJsonFile();
		if (returnData != null && daAnim == returnID)
			returnData = pendingJsonData;
		pendingJsonData = null;
		try
		{
			if (!FileSystem.exists('assets/offsets'))
				FileSystem.createDirectory('assets/offsets');
			File.saveContent('assets/offsets/' + daAnim + '_' + curStage + '_offsets.txt', "STAGE_POS: " + stageX + " " + stageY);
			for (anim => offsets in char.animOffsets)
				origOffsets.set(anim, [offsets[0], offsets[1]]);
			dirty = false;
			refreshList();
			updateInfoText();
			showStatus("JSON saved. Rebuild to use offsets in gameplay.");
		}
		catch (e:Dynamic)
		{
			showStatus("JSON saved, but stage position could not be saved: " + Std.string(e), FlxColor.RED);
			FlxG.log.warn("Could not save stage position: " + Std.string(e));
		}
	}

	function onJsonCancelled(_:Event):Void
	{
		clearJsonFile();
		pendingJsonData = null;
		showStatus("JSON save cancelled; offsets remain unsaved.", FlxColor.ORANGE);
	}

	function onJsonError(event:IOErrorEvent):Void
	{
		var message = event.text;
		clearJsonFile();
		pendingJsonData = null;
		showStatus("Could not save JSON offsets: " + message, FlxColor.RED);
		FlxG.log.warn("Could not save JSON offsets: " + message);
	}

	function clearJsonFile():Void
	{
		jsonFile.removeEventListener(Event.COMPLETE, onJsonSaved);
		jsonFile.removeEventListener(Event.CANCEL, onJsonCancelled);
		jsonFile.removeEventListener(IOErrorEvent.IO_ERROR, onJsonError);
		jsonFile = null;
	}

	override function destroy():Void
	{
		disposed = true;
		if (jsonFile != null)
			clearJsonFile();
		super.destroy();
	}
}