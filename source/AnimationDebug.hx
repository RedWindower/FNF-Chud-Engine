package;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.addons.display.FlxGridOverlay;
import flixel.addons.ui.FlxUI;
import flixel.addons.ui.FlxUICheckBox;
import flixel.addons.ui.FlxUIDropDownMenu;
import flixel.addons.ui.FlxUINumericStepper;
import flixel.addons.ui.FlxUITabMenu;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.ui.FlxButton;
import flixel.util.FlxColor;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.net.FileFilter;
import openfl.net.FileReference;

using StringTools;

/**
 * Overhauled Offset Editor (formerly AnimationDebug).
 * Features: clickable animation list, undo/redo, onion-skin ghost with silhouette tint,
 * origin crosshair & foot baseline, frame stepping/pause, auto-sing sequence test,
 * copy/paste offsets, zoom-compensated drag & drop, and save/load *Offsets.txt.
 */
class AnimationDebug extends MusicBeatState
{
	static var MAX_UNDO:Int = 50;

	var _file:FileReference;
	var _loadFile:FileReference;

	var char:Character;
	var ghostChar:Character;
	var textAnim:FlxText;
	var frameInfoText:FlxText;
	var statusText:FlxText;
	var topBarBG:FlxSprite;
	var listBG:FlxSprite;
	var dumbTexts:FlxTypedGroup<FlxText>;
	var animList:Array<String> = [];
	var curAnim:Int = 0;
	var daAnim:String = 'bf';
	var ghostAnimName:String = 'idle';
	var showGhost:Bool = true;
	var tintGhost:Bool = false;
	var showGuides:Bool = true;
	var ghostAlpha:Float = 0.5;
	var isPlayerPreview:Bool = false;
	var fromEditors:Bool = false;

	// Playback / Sequence test
	var animPaused:Bool = false;
	var autoSequence:Bool = false;
	var seqTimer:Float = 0;
	var seqIndex:Int = 0;
	var seqOrder:Array<String> = ['idle', 'singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];

	// Undo / Redo & Clipboard
	var undoStack:Array<Map<String, Array<Float>>> = [];
	var redoStack:Array<Map<String, Array<Float>>> = [];
	var copiedOffset:Array<Float> = null;

	var camGame:FlxCamera;
	var camHUD:FlxCamera;
	var camFollow:FlxObject;

	// Guides
	var guideH:FlxSprite;
	var guideV:FlxSprite;
	var baseline:FlxSprite;

	// Backgrounds
	var bgMode:Int = 0; // 0 = stage, 1 = dark grid, 2 = solid gray
	var bgGrid:FlxSprite;
	var bgGray:FlxSprite;
	var background:FlxSprite;
	var curt:FlxSprite;
	var front:FlxSprite;

	var UI_box:FlxUITabMenu;
	var offsetX:FlxUINumericStepper;
	var offsetY:FlxUINumericStepper;
	var ghostAlphaStepper:FlxUINumericStepper;
	var charDropDown:FlxUIDropDownMenu;
	var bgDropDown:FlxUIDropDownMenu;
	var checkGhost:FlxUICheckBox;
	var checkTintGhost:FlxUICheckBox;
	var checkGuides:FlxUICheckBox;
	var checkFlip:FlxUICheckBox;
	var checkPlayer:FlxUICheckBox;

	var characters:Array<String> = [];
	var helpText:FlxText;
	var showHelp:Bool = true;

	var dragging:Bool = false;
	var dragStartMouse:FlxPoint = new FlxPoint();
	var dragStartOffset:FlxPoint = new FlxPoint();
	var dragUndoPushed:Bool = false;
	var panning:Bool = false;
	var panStartMouse:FlxPoint = new FlxPoint();
	var panStartCam:FlxPoint = new FlxPoint();

	var statusTimer:Float = 0;

	public function new(daAnim:String = 'bf', ?fromEditors:Bool = false)
	{
		super();
		this.daAnim = daAnim;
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

		bgGrid = FlxGridOverlay.create(40, 40, 2560, 1440, true, 0xFF2B2B33, 0xFF1E1E24);
		bgGrid.screenCenter();
		bgGrid.scrollFactor.set(0.5, 0.5);
		bgGrid.visible = false;
		add(bgGrid);

		bgGray = new FlxSprite(-1000, -1000).makeGraphic(3200, 2400, 0xFF3A3A44);
		bgGray.scrollFactor.set();
		bgGray.visible = false;
		add(bgGray);

		background = new FlxSprite(-600, -525).loadGraphic(Paths.image('stageback', 'shared'));
		front = new FlxSprite(-650, 325).loadGraphic(Paths.image('stagefront', 'shared'));
		curt = new FlxSprite(-500, -625).loadGraphic(Paths.image('stagecurtains', 'shared'));
		background.antialiasing = FlxG.save.data.antialiasing;
		front.antialiasing = FlxG.save.data.antialiasing;
		curt.antialiasing = FlxG.save.data.antialiasing;

		background.screenCenter(X);
		background.scale.set(0.7, 0.7);
		front.screenCenter(X);
		front.scale.set(0.7, 0.7);
		curt.screenCenter(X);
		curt.scale.set(0.7, 0.7);
		background.scrollFactor.set(0.9, 0.9);
		curt.scrollFactor.set(0.9, 0.9);
		front.scrollFactor.set(0.9, 0.9);

		add(background);
		add(front);
		add(curt);

		// Reference origin crosshair & foot baseline
		guideH = new FlxSprite(-2000, 0).makeGraphic(5000, 2, 0x8800FFFF);
		guideV = new FlxSprite(0, -2000).makeGraphic(2, 5000, 0x8800FFFF);
		baseline = new FlxSprite(-2000, 0).makeGraphic(5000, 3, 0xAAFFEA00);
		add(guideH);
		add(guideV);
		add(baseline);

		characters = EditorData.getCharacterList();
		if (characters.length == 0)
			characters = ['bf', 'dad', 'gf'];

		loadCharacter(daAnim);

		// Fixed HUD header bar
		topBarBG = new FlxSprite(0, 0).makeGraphic(FlxG.width, 50, 0xCC11111A);
		topBarBG.scrollFactor.set();
		topBarBG.cameras = [camHUD];
		add(topBarBG);

		// Left animation list panel
		listBG = new FlxSprite(8, 58).makeGraphic(232, FlxG.height - 68, 0xAA11111A);
		listBG.scrollFactor.set();
		listBG.cameras = [camHUD];
		add(listBG);

		dumbTexts = new FlxTypedGroup<FlxText>();
		dumbTexts.cameras = [camHUD];
		add(dumbTexts);

		textAnim = new FlxText(16, 11, 0, "", 22);
		textAnim.setFormat("VCR OSD Mono", 22, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		textAnim.borderSize = 2;
		textAnim.scrollFactor.set();
		textAnim.cameras = [camHUD];
		add(textAnim);

		frameInfoText = new FlxText(254, 62, 0, "", 16);
		frameInfoText.setFormat("VCR OSD Mono", 16, 0xFF7CE8FF, LEFT, OUTLINE, FlxColor.BLACK);
		frameInfoText.scrollFactor.set();
		frameInfoText.cameras = [camHUD];
		add(frameInfoText);

		statusText = new FlxText(254, 88, 0, "", 16);
		statusText.setFormat("VCR OSD Mono", 16, FlxColor.LIME, LEFT, OUTLINE, FlxColor.BLACK);
		statusText.scrollFactor.set();
		statusText.cameras = [camHUD];
		add(statusText);

		var tabs = [{name: "Offsets", label: 'Offsets'}, {name: "Tools", label: 'Tools'}];
		UI_box = new FlxUITabMenu(null, tabs, true);
		UI_box.scrollFactor.set();
		UI_box.resize(270, 415);
		UI_box.x = FlxG.width - UI_box.width - 14;
		UI_box.y = 58;
		add(UI_box);

		addOffsetUI();
		addToolsUI();
		UI_box.cameras = [camHUD];

		addHelpText();
		genBoyOffsets(true, true);
		syncStepperValues();
		updateGuides();

		camFollow = new FlxObject(0, 0, 2, 2);
		camFollow.screenCenter();
		add(camFollow);
		camGame.follow(camFollow);

		super.create();
	}

	function loadCharacter(charName:String):Void
	{
		daAnim = charName;
		undoStack = [];
		redoStack = [];

		if (ghostChar != null)
		{
			remove(ghostChar);
			ghostChar.destroy();
		}
		if (char != null)
		{
			remove(char);
			char.destroy();
		}

		ghostChar = new Character(0, 0, charName, isPlayerPreview);
		ghostChar.debugMode = true;
		ghostChar.screenCenter();
		ghostChar.alpha = ghostAlpha;
		ghostChar.color = tintGhost ? 0xFF4488FF : FlxColor.WHITE;
		ghostChar.visible = showGhost;
		add(ghostChar);

		char = new Character(0, 0, charName, isPlayerPreview);
		char.debugMode = true;
		char.screenCenter();
		add(char);

		ghostChar.setPosition(char.x, char.y);
		ghostChar.flipX = char.flipX;

		if (char.animation.getByName('idle') != null)
			ghostAnimName = 'idle';
		else if (char.animation.getByName('danceRight') != null)
			ghostAnimName = 'danceRight';
		else if (char.animation.getNameList().length > 0)
			ghostAnimName = char.animation.getNameList()[0];

		if (ghostChar.animation.getByName(ghostAnimName) != null)
			ghostChar.playAnim(ghostAnimName, true);

		for (animName in char.animation.getNameList())
		{
			if (!char.animOffsets.exists(animName))
				char.addOffset(animName, 0, 0);
		}
		updateGuides();
	}

	function updateGuides():Void
	{
		if (guideH == null || char == null)
			return;
		guideH.visible = showGuides;
		guideV.visible = showGuides;
		baseline.visible = showGuides;
		var cx = char.x + char.width * 0.5;
		var cy = char.y + char.height * 0.5;
		guideH.y = cy;
		guideV.x = cx;
		baseline.y = char.y + char.height;
	}

	function addOffsetUI():Void
	{
		var tab = new FlxUI(null, UI_box);
		tab.name = "Offsets";

		var charLabel = new FlxText(10, 8, 0, "Character:");
		var bgLabel = new FlxText(10, 56, 0, "Background:");

		var offXLabel = new FlxText(10, 106, 0, "Offset X:");
		offsetX = new FlxUINumericStepper(10, 122, 1, 0, -2000, 2000, 0);
		offsetX.name = 'offset_x';

		var offYLabel = new FlxText(135, 106, 0, "Offset Y:");
		offsetY = new FlxUINumericStepper(135, 122, 1, 0, -2000, 2000, 0);
		offsetY.name = 'offset_y';

		var alphaLabel = new FlxText(10, 152, 0, "Ghost Alpha:");
		ghostAlphaStepper = new FlxUINumericStepper(10, 168, 0.05, ghostAlpha, 0.0, 1.0, 2);
		ghostAlphaStepper.name = 'ghost_alpha';

		var setGhostBtn = new FlxButton(135, 166, "Set Ghost", function()
		{
			if (animList.length > 0)
			{
				ghostAnimName = animList[curAnim];
				if (ghostChar.animation.getByName(ghostAnimName) != null)
				{
					syncGhostOffsets();
					setStatus("Ghost set to: " + ghostAnimName);
				}
			}
		});

		checkGhost = new FlxUICheckBox(10, 198, null, null, "Show Ghost (G)", 125);
		checkGhost.checked = showGhost;
		checkGhost.callback = function()
		{
			showGhost = checkGhost.checked;
			ghostChar.visible = showGhost;
		};

		checkTintGhost = new FlxUICheckBox(135, 198, null, null, "Tint Ghost", 115);
		checkTintGhost.checked = tintGhost;
		checkTintGhost.callback = function()
		{
			tintGhost = checkTintGhost.checked;
			ghostChar.color = tintGhost ? 0xFF4488FF : FlxColor.WHITE;
		};

		checkFlip = new FlxUICheckBox(10, 224, null, null, "Flip X (F)", 115);
		checkFlip.checked = char.flipX;
		checkFlip.callback = function()
		{
			char.flipX = checkFlip.checked;
			ghostChar.flipX = checkFlip.checked;
		};

		checkPlayer = new FlxUICheckBox(135, 224, null, null, "Is Player", 115);
		checkPlayer.checked = isPlayerPreview;
		checkPlayer.callback = function()
		{
			isPlayerPreview = checkPlayer.checked;
			loadCharacter(daAnim);
			checkFlip.checked = char.flipX;
			genBoyOffsets(true, true);
			syncStepperValues();
			setStatus(isPlayerPreview ? "Player preview ON" : "Opponent preview ON");
		};

		checkGuides = new FlxUICheckBox(10, 250, null, null, "Show Guides / Baseline (B)", 200);
		checkGuides.checked = showGuides;
		checkGuides.callback = function()
		{
			showGuides = checkGuides.checked;
			updateGuides();
		};

		var copyBtn = new FlxButton(10, 282, "Copy Offset", function() copyCurrentOffset());
		var pasteBtn = new FlxButton(135, 282, "Paste Offset", function() pasteCurrentOffset());

		var saveBtn = new FlxButton(10, 314, "Save (Ctrl+S)", function() saveBoyOffsets());
		var loadBtn = new FlxButton(135, 314, "Load .txt", function() loadOffsetsDialog());

		var openCharEdBtn = new FlxButton(10, 346, "Char Editor", function()
		{
			FlxG.switchState(new CharacterEditorState(char.curCharacter, true));
		});
		var backBtn = new FlxButton(135, 346, "Exit (ESC)", function() exitState());

		bgDropDown = new FlxUIDropDownMenu(10, 72, FlxUIDropDownMenu.makeStrIdLabelArray(["Stage", "Dark Grid", "Solid Gray"], true), function(choice:String)
		{
			bgMode = Std.parseInt(choice);
			updateBackgroundMode();
		});
		bgDropDown.selectedLabel = "Stage";

		charDropDown = new FlxUIDropDownMenu(10, 24, FlxUIDropDownMenu.makeStrIdLabelArray(characters, true), function(selected:String)
		{
			var idx = Std.parseInt(selected);
			if (idx != null && idx >= 0 && idx < characters.length)
			{
				loadCharacter(characters[idx]);
				checkFlip.checked = char.flipX;
				curAnim = 0;
				genBoyOffsets(true, true);
				if (animList.length > 0)
					char.playAnim(animList[curAnim], true);
				syncStepperValues();
				setStatus("Loaded: " + characters[idx]);
			}
		});
		charDropDown.selectedLabel = char.curCharacter;

		tab.add(charLabel);
		tab.add(bgLabel);
		tab.add(offXLabel);
		tab.add(offsetX);
		tab.add(offYLabel);
		tab.add(offsetY);
		tab.add(alphaLabel);
		tab.add(ghostAlphaStepper);
		tab.add(setGhostBtn);
		tab.add(checkGhost);
		tab.add(checkTintGhost);
		tab.add(checkFlip);
		tab.add(checkPlayer);
		tab.add(checkGuides);
		tab.add(copyBtn);
		tab.add(pasteBtn);
		tab.add(saveBtn);
		tab.add(loadBtn);
		tab.add(openCharEdBtn);
		tab.add(backBtn);
		tab.add(bgDropDown);
		tab.add(charDropDown);

		UI_box.addGroup(tab);
	}

	function addToolsUI():Void
	{
		var tab = new FlxUI(null, UI_box);
		tab.name = "Tools";

		var playbackLabel = new FlxText(10, 10, 240, "Animation Playback & Frames:");
		var pauseBtn = new FlxButton(10, 32, "Play / Pause", function() togglePauseAnim());
		var replayBtn = new FlxButton(135, 32, "Replay (Spc)", function() replayAnim());
		var prevFrameBtn = new FlxButton(10, 64, "< Frame (,)", function() stepFrame(-1));
		var nextFrameBtn = new FlxButton(135, 64, "Frame > (.)", function() stepFrame(1));

		var seqLabel = new FlxText(10, 104, 240, "Sequence Preview:");
		var seqBtn = new FlxButton(10, 126, "Auto-Test (T)", function() toggleAutoSequence());

		var historyLabel = new FlxText(10, 168, 240, "History & Reset:");
		var undoBtn = new FlxButton(10, 190, "Undo (Ctrl+Z)", function() undo());
		var redoBtn = new FlxButton(135, 190, "Redo (Ctrl+Y)", function() redo());
		var resetOneBtn = new FlxButton(10, 224, "Reset Anim", function()
		{
			if (animList.length == 0)
				return;
			pushUndo();
			var name = animList[curAnim];
			char.animOffsets.set(name, [0, 0]);
			syncGhostOffsets();
			char.playAnim(name, true);
			syncStepperValues();
			genBoyOffsets(false);
			setStatus("Reset offset: " + name);
		});
		var resetAllBtn = new FlxButton(135, 224, "Reset All", function()
		{
			pushUndo();
			for (k in char.animOffsets.keys())
				char.animOffsets.set(k, [0, 0]);
			syncGhostOffsets();
			if (animList.length > 0)
				char.playAnim(animList[curAnim], true);
			syncStepperValues();
			genBoyOffsets(false);
			setStatus("Reset all offsets to 0, 0");
		});

		var tip = new FlxText(10, 270, 245,
			"Tips:\n- Click any anim name on the left list to select it.\n- Use , / . to step individual frames.\n- Toggle 'Tint Ghost' for crisp blue onion-skin contrast.\n- Press B to show/hide foot baseline.",
			12);
		tip.color = 0xFFDDDDDD;

		tab.add(playbackLabel);
		tab.add(pauseBtn);
		tab.add(replayBtn);
		tab.add(prevFrameBtn);
		tab.add(nextFrameBtn);
		tab.add(seqLabel);
		tab.add(seqBtn);
		tab.add(historyLabel);
		tab.add(undoBtn);
		tab.add(redoBtn);
		tab.add(resetOneBtn);
		tab.add(resetAllBtn);
		tab.add(tip);

		UI_box.addGroup(tab);
	}

	function snapshotOffsets():Map<String, Array<Float>>
	{
		var snap = new Map<String, Array<Float>>();
		for (k => v in char.animOffsets)
			snap.set(k, [v[0], v[1]]);
		return snap;
	}

	function pushUndo():Void
	{
		undoStack.push(snapshotOffsets());
		if (undoStack.length > MAX_UNDO)
			undoStack.shift();
		redoStack = [];
	}

	function restoreOffsets(snap:Map<String, Array<Float>>):Void
	{
		for (k => v in snap)
			char.animOffsets.set(k, [v[0], v[1]]);
		syncGhostOffsets();
		if (animList.length > 0)
			char.playAnim(animList[curAnim], true);
		syncStepperValues();
		genBoyOffsets(false);
	}

	function undo():Void
	{
		if (undoStack.length == 0)
		{
			setStatus("Nothing to undo");
			return;
		}
		redoStack.push(snapshotOffsets());
		restoreOffsets(undoStack.pop());
		setStatus("Undo");
	}

	function redo():Void
	{
		if (redoStack.length == 0)
		{
			setStatus("Nothing to redo");
			return;
		}
		undoStack.push(snapshotOffsets());
		restoreOffsets(redoStack.pop());
		setStatus("Redo");
	}

	function copyCurrentOffset():Void
	{
		if (animList.length == 0)
			return;
		var cur = char.animOffsets.get(animList[curAnim]);
		if (cur != null)
		{
			copiedOffset = [cur[0], cur[1]];
			setStatus("Copied: [" + Math.round(cur[0]) + ", " + Math.round(cur[1]) + "]");
		}
	}

	function pasteCurrentOffset():Void
	{
		if (animList.length == 0 || copiedOffset == null)
		{
			setStatus("No offset copied yet");
			return;
		}
		pushUndo();
		var name = animList[curAnim];
		char.animOffsets.set(name, [copiedOffset[0], copiedOffset[1]]);
		if (name == ghostAnimName)
			syncGhostOffsets();
		char.playAnim(name, true);
		syncStepperValues();
		genBoyOffsets(false);
		setStatus("Pasted offset to " + name);
	}

	function togglePauseAnim():Void
	{
		if (char.animation.curAnim == null)
			return;
		animPaused = !animPaused;
		char.animation.curAnim.paused = animPaused;
		setStatus(animPaused ? "Animation paused" : "Animation playing");
	}

	function replayAnim():Void
	{
		if (animList.length == 0)
			return;
		animPaused = false;
		char.playAnim(animList[curAnim], true);
	}

	function stepFrame(dir:Int):Void
	{
		if (char.animation.curAnim == null)
			return;
		animPaused = true;
		char.animation.curAnim.paused = true;
		var num = char.animation.curAnim.numFrames;
		if (num > 0)
		{
			var next = (char.animation.curAnim.curFrame + dir + num) % num;
			char.animation.curAnim.curFrame = next;
		}
	}

	function toggleAutoSequence():Void
	{
		autoSequence = !autoSequence;
		seqTimer = 0;
		seqIndex = 0;
		setStatus(autoSequence ? "Auto-test sequence ON" : "Auto-test sequence OFF");
	}

	function updateBackgroundMode():Void
	{
		var isStage = bgMode == 0;
		background.visible = isStage;
		front.visible = isStage;
		curt.visible = isStage;
		bgGrid.visible = bgMode == 1;
		bgGray.visible = bgMode == 2;
	}

	function copyOffsets(src:Map<String, Array<Dynamic>>):Map<String, Array<Dynamic>>
	{
		var dst = new Map<String, Array<Dynamic>>();
		for (k => v in src)
			dst.set(k, [v[0], v[1]]);
		return dst;
	}

	function syncGhostOffsets():Void
	{
		if (ghostChar == null || char == null)
			return;
		ghostChar.animOffsets = copyOffsets(char.animOffsets);
		if (ghostChar.animation.getByName(ghostAnimName) != null)
			ghostChar.playAnim(ghostAnimName, true);
	}

	function genBoyOffsets(pushList:Bool = true, ?cleanArray:Bool = false):Void
	{
		while (dumbTexts.members.length > 0)
		{
			var t = dumbTexts.members[0];
			t.destroy();
			dumbTexts.remove(t, true);
		}

		if (cleanArray)
		{
			animList.splice(0, animList.length);
			pushList = true;
		}

		if (pushList)
		{
			animList = [];
			for (anim in char.animOffsets.keys())
				animList.push(anim);
			animList.sort(function(a, b) return a < b ? -1 : (a > b ? 1 : 0));
		}

		if (curAnim >= animList.length)
			curAnim = 0;
		if (curAnim < 0)
			curAnim = animList.length > 0 ? animList.length - 1 : 0;

		var daLoop:Int = 0;
		for (anim in animList)
		{
			var offsets = char.animOffsets.get(anim);
			if (offsets == null)
				continue;
			var prefix = (daLoop == curAnim) ? "> " : "  ";
			var text:FlxText = new FlxText(14, 66 + (20 * daLoop), 220, prefix + anim + ": [" + Math.round(offsets[0]) + ", " + Math.round(offsets[1]) + "]", 14);
			text.scrollFactor.set();
			text.setFormat("VCR OSD Mono", 14, daLoop == curAnim ? FlxColor.YELLOW : FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
			text.cameras = [camHUD];
			dumbTexts.add(text);
			daLoop++;
		}
	}

	function syncStepperValues():Void
	{
		if (offsetX == null || offsetY == null || animList.length == 0)
			return;
		var cur = char.animOffsets.get(animList[curAnim]);
		if (cur != null)
		{
			offsetX.value = Math.round(cur[0]);
			offsetY.value = Math.round(cur[1]);
		}
	}

	function setStatus(msg:String):Void
	{
		if (statusText != null)
			statusText.text = msg;
		statusTimer = 3.0;
	}

	function saveBoyOffsets():Void
	{
		var keys:Array<String> = [];
		for (k in char.animOffsets.keys())
			keys.push(k);
		keys.sort(function(a, b) return a < b ? -1 : (a > b ? 1 : 0));

		var result = "";
		for (anim in keys)
		{
			var offsets = char.animOffsets.get(anim);
			if (offsets != null)
				result += anim + " " + Math.round(offsets[0]) + " " + Math.round(offsets[1]) + "\n";
		}

		if (result.length > 0)
		{
			_file = new FileReference();
			_file.addEventListener(Event.COMPLETE, onSaveComplete);
			_file.addEventListener(Event.CANCEL, onSaveCancel);
			_file.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
			_file.save(result.trim(), char.curCharacter + "Offsets.txt");
		}
	}

	function loadOffsetsDialog():Void
	{
		_loadFile = new FileReference();
		_loadFile.addEventListener(Event.SELECT, onLoadSelect);
		_loadFile.addEventListener(Event.CANCEL, onLoadCancel);
		_loadFile.addEventListener(IOErrorEvent.IO_ERROR, onLoadError);
		_loadFile.browse([new FileFilter("Offset Text (*.txt)", "*.txt")]);
	}

	function onLoadSelect(_):Void
	{
		_loadFile.removeEventListener(Event.SELECT, onLoadSelect);
		_loadFile.addEventListener(Event.COMPLETE, onLoadComplete);
		_loadFile.load();
	}

	function onLoadComplete(_):Void
	{
		pushUndo();
		var raw:String = _loadFile.data != null ? _loadFile.data.toString() : "";
		var map = EditorData.parseOffsetsText(raw);
		var count:Int = 0;
		for (k => v in map)
		{
			char.animOffsets.set(k, [v[0], v[1]]);
			count++;
		}
		syncGhostOffsets();
		genBoyOffsets(true, true);
		if (animList.length > 0)
			char.playAnim(animList[curAnim], true);
		syncStepperValues();
		setStatus("Loaded " + count + " offset(s)");
		cleanupLoadFile();
	}

	function onLoadCancel(_):Void cleanupLoadFile();
	function onLoadError(_):Void { setStatus("Failed to load offsets file"); cleanupLoadFile(); }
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

	function onSaveComplete(_):Void { setStatus("Saved " + char.curCharacter + "Offsets.txt"); cleanupSaveFile(); }
	function onSaveCancel(_):Void cleanupSaveFile();
	function onSaveError(_):Void { setStatus("Error saving offsets!"); cleanupSaveFile(); }
	function cleanupSaveFile():Void
	{
		if (_file == null)
			return;
		_file.removeEventListener(Event.COMPLETE, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}

	function addHelpText():Void
	{
		var helpTextValue = "Controls:\n"
			+ "W/S / Click List : Cycle Anim\n"
			+ "Space : Replay | , / . : Step Frame\n"
			+ "Arrows : Offset x1 (Shift x10)\n"
			+ "Left-Drag : Drag Offset\n"
			+ "Right-Drag / I/J/K/L : Pan Cam\n"
			+ "Q/E / Wheel : Zoom | R : Reset Cam\n"
			+ "F : Flip | G : Ghost | B : Guides\n"
			+ "T : Auto-Test | Ctrl+Z/Y : Undo/Redo\n"
			+ "Ctrl+S : Save | ESC : Exit | F1 : Help";

		helpText = new FlxText(UI_box.x, 0, UI_box.width, helpTextValue, 12);
		helpText.setFormat("VCR OSD Mono", 12, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		helpText.y = FlxG.height - helpText.height - 12;
		helpText.scrollFactor.set();
		helpText.cameras = [camHUD];
		helpText.visible = showHelp;
		add(helpText);
	}

	override function getEvent(id:String, sender:Dynamic, data:Dynamic, ?params:Array<Dynamic>)
	{
		if (id == FlxUINumericStepper.CHANGE_EVENT && (sender is FlxUINumericStepper))
		{
			var stepper:FlxUINumericStepper = cast sender;
			switch (stepper.name)
			{
				case 'offset_x':
					if (animList.length > 0)
					{
						var name = animList[curAnim];
						char.animOffsets.get(name)[0] = stepper.value;
						if (name == ghostAnimName)
							syncGhostOffsets();
						char.playAnim(name, true);
						genBoyOffsets(false);
					}
				case 'offset_y':
					if (animList.length > 0)
					{
						var name = animList[curAnim];
						char.animOffsets.get(name)[1] = stepper.value;
						if (name == ghostAnimName)
							syncGhostOffsets();
						char.playAnim(name, true);
						genBoyOffsets(false);
					}
				case 'ghost_alpha':
					ghostAlpha = stepper.value;
					ghostChar.alpha = ghostAlpha;
			}
		}
	}

	function isMouseOverUI():Bool
	{
		var sp = FlxG.mouse.getScreenPosition(camHUD);
		if (sp.y <= 52)
			return true;
		if (sp.x >= UI_box.x && sp.x <= UI_box.x + UI_box.width && sp.y >= UI_box.y && sp.y <= UI_box.y + UI_box.height + 24)
			return true;
		return false;
	}

	function isMouseOverAnimList():Bool
	{
		var sp = FlxG.mouse.getScreenPosition(camHUD);
		return sp.x >= listBG.x && sp.x <= listBG.x + listBG.width && sp.y >= listBG.y && sp.y <= listBG.y + listBG.height;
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

		// Auto-test sequence cycling
		if (autoSequence)
		{
			seqTimer += elapsed;
			if (seqTimer >= 0.55)
			{
				seqTimer = 0;
				for (tries in 0...seqOrder.length)
				{
					var cand = seqOrder[(seqIndex + tries) % seqOrder.length];
					var idx = animList.indexOf(cand);
					if (idx != -1)
					{
						curAnim = idx;
						seqIndex = (seqIndex + tries + 1) % seqOrder.length;
						char.playAnim(cand, true);
						syncStepperValues();
						genBoyOffsets(false);
						break;
					}
				}
			}
		}

		if (char.animation.curAnim != null)
		{
			textAnim.text = "OFFSET EDITOR  |  " + char.curCharacter + "  |  " + char.animation.curAnim.name + "  |  Zoom: " + HelperFunctions.truncateFloat(camGame.zoom, 2);
			frameInfoText.text = "Frame: " + char.animation.curAnim.curFrame + " / " + Math.max(0, char.animation.curAnim.numFrames - 1)
				+ (animPaused ? " [PAUSED]" : "")
				+ (undoStack.length > 0 ? "  |  Undo: " + undoStack.length : "");
		}
		else
		{
			textAnim.text = "OFFSET EDITOR  |  " + char.curCharacter;
			frameInfoText.text = "(no animation)";
		}

		var overUI = isMouseOverUI();
		var overList = isMouseOverAnimList();

		// Clickable animation list
		if (overList && FlxG.mouse.justPressed && animList.length > 0)
		{
			var sp = FlxG.mouse.getScreenPosition(camHUD);
			var clicked = Math.floor((sp.y - 66) / 20);
			if (clicked >= 0 && clicked < animList.length)
			{
				curAnim = clicked;
				animPaused = false;
				char.playAnim(animList[curAnim], true);
				syncStepperValues();
				genBoyOffsets(false);
			}
		}

		// Mouse wheel zoom
		if (!overUI && !overList && FlxG.mouse.wheel != 0)
			camGame.zoom = FlxMath.bound(camGame.zoom + FlxG.mouse.wheel * 0.1, 0.2, 4.0);

		// Left-click drag to adjust animation offset smoothly
		if (!overUI && !overList && FlxG.mouse.justPressed && animList.length > 0)
		{
			dragging = true;
			dragUndoPushed = false;
			var sp = FlxG.mouse.getScreenPosition(camHUD);
			dragStartMouse.set(sp.x, sp.y);
			var cur = char.animOffsets.get(animList[curAnim]);
			dragStartOffset.set(cur != null ? cur[0] : 0, cur != null ? cur[1] : 0);
		}
		if (dragging)
		{
			if (FlxG.mouse.pressed && animList.length > 0)
			{
				var sp = FlxG.mouse.getScreenPosition(camHUD);
				var dx = (sp.x - dragStartMouse.x) / camGame.zoom;
				var dy = (sp.y - dragStartMouse.y) / camGame.zoom;
				if (!dragUndoPushed && (Math.abs(dx) > 1 || Math.abs(dy) > 1))
				{
					pushUndo();
					dragUndoPushed = true;
				}
				var name = animList[curAnim];
				var cur = char.animOffsets.get(name);
				if (cur != null)
				{
					cur[0] = Math.round(dragStartOffset.x - dx);
					cur[1] = Math.round(dragStartOffset.y - dy);
					char.playAnim(name, true);
					if (name == ghostAnimName)
						syncGhostOffsets();
					syncStepperValues();
					genBoyOffsets(false);
				}
			}
			else
			{
				dragging = false;
			}
		}

		// Right-click drag to pan camera
		if (!overUI && !overList && FlxG.mouse.justPressedRight)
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

		if (FlxG.keys.pressed.CONTROL)
		{
			if (FlxG.keys.justPressed.S)
				saveBoyOffsets();
			if (FlxG.keys.justPressed.Z)
				undo();
			if (FlxG.keys.justPressed.Y)
				redo();
			if (FlxG.keys.justPressed.C)
				copyCurrentOffset();
			if (FlxG.keys.justPressed.V)
				pasteCurrentOffset();
		}
		else
		{
			if (FlxG.keys.justPressed.E)
				camGame.zoom = FlxMath.bound(camGame.zoom + 0.15, 0.2, 4.0);
			if (FlxG.keys.justPressed.Q)
				camGame.zoom = FlxMath.bound(camGame.zoom - 0.15, 0.2, 4.0);
			if (FlxG.keys.justPressed.R)
			{
				camGame.zoom = 1.0;
				camFollow.screenCenter();
				setStatus("Camera reset");
			}
			if (FlxG.keys.justPressed.F)
			{
				char.flipX = !char.flipX;
				ghostChar.flipX = char.flipX;
				if (checkFlip != null)
					checkFlip.checked = char.flipX;
			}
			if (FlxG.keys.justPressed.G)
			{
				showGhost = !showGhost;
				ghostChar.visible = showGhost;
				if (checkGhost != null)
					checkGhost.checked = showGhost;
			}
			if (FlxG.keys.justPressed.B)
			{
				showGuides = !showGuides;
				if (checkGuides != null)
					checkGuides.checked = showGuides;
				updateGuides();
			}
			if (FlxG.keys.justPressed.T)
				toggleAutoSequence();
			if (FlxG.keys.justPressed.COMMA)
				stepFrame(-1);
			if (FlxG.keys.justPressed.PERIOD)
				stepFrame(1);

			var panSpeed:Float = FlxG.keys.pressed.SHIFT ? 600 : 280;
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

			if (animList.length > 0)
			{
				if (FlxG.keys.justPressed.W)
				{
					curAnim = (curAnim - 1 + animList.length) % animList.length;
					animPaused = false;
					char.playAnim(animList[curAnim], true);
					syncStepperValues();
					genBoyOffsets(false);
				}
				if (FlxG.keys.justPressed.S)
				{
					curAnim = (curAnim + 1) % animList.length;
					animPaused = false;
					char.playAnim(animList[curAnim], true);
					syncStepperValues();
					genBoyOffsets(false);
				}
				if (FlxG.keys.justPressed.SPACE)
					replayAnim();

				var upP = FlxG.keys.justPressed.UP;
				var rightP = FlxG.keys.justPressed.RIGHT;
				var downP = FlxG.keys.justPressed.DOWN;
				var leftP = FlxG.keys.justPressed.LEFT;

				if (upP || rightP || downP || leftP)
				{
					pushUndo();
					var multiplier = FlxG.keys.pressed.SHIFT ? 10 : 1;
					var name = animList[curAnim];
					var cur = char.animOffsets.get(name);
					if (cur != null)
					{
						if (upP)
							cur[1] += multiplier;
						if (downP)
							cur[1] -= multiplier;
						if (leftP)
							cur[0] += multiplier;
						if (rightP)
							cur[0] -= multiplier;

						if (name == ghostAnimName)
							syncGhostOffsets();
						char.playAnim(name, true);
						syncStepperValues();
						genBoyOffsets(false);
					}
				}
			}
		}

		if (FlxG.keys.justPressed.F1)
		{
			showHelp = !showHelp;
			FlxG.save.data.showHelp = showHelp;
			helpText.visible = showHelp;
		}

		super.update(elapsed);
	}
}
