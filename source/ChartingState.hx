package;

import Section.SwagSection;
import Song.SwagSong;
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
import flixel.system.FlxSound;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.ui.FlxButton;
import flixel.util.FlxColor;
import haxe.Json;
import haxe.io.Bytes;
import lime.media.AudioBuffer;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.geom.Rectangle;
import openfl.net.FileFilter;
import openfl.net.FileReference;
import openfl.utils.Assets as OpenFlAssets;
#if sys
import openfl.media.Sound;
import sys.FileSystem;
import sys.io.File;
#end
#if windows
import Discord.DiscordClient;
#end

using StringTools;

/**
 * Overhauled Chart Editor for Kade Engine 1.7.
 * Features a fast 3-section sliding grid, accurate BPM/quant snapping,
 * colored sustains, waveform overlay, undo/redo stack, copy/paste/swap/mirror,
 * separate P1/P2 hitsounds, metronome, playback speed, and safe JSON import/export.
 */
class ChartingState extends MusicBeatState
{
	public static var instance:ChartingState;
	public static var _song:SwagSong;
	public static var lastSection:Int = 0;
	public static var lengthInSteps:Float = 0;
	public static var lengthInBeats:Float = 0;
	public static var latestChartVersion:String = "2";
	public static var leftIcon:HealthIcon;
	public static var rightIcon:HealthIcon;

	static var QUANT_LIST:Array<Int> = [4, 8, 12, 16, 20, 24, 32, 48, 64];
	static var ZOOM_LIST:Array<Float> = [0.5, 0.75, 1.0, 1.5, 2.0, 3.0];
	static var NOTE_COLORS:Array<FlxColor> = [0xFFC24B99, 0xFF00FFFF, 0xFF12FA05, 0xFFF9393F];
	static var MAX_UNDO:Int = 40;

	var _saveFile:FileReference;
	var _loadFile:FileReference;

	// Layout constants
	var GRID_SIZE:Int = 40;
	var GRID_X:Float = 150;

	// Cameras
	var camGame:FlxCamera;
	var camHUD:FlxCamera;
	var camFollow:FlxObject;

	// Audio
	var vocals:FlxSound;
	var speed:Float = 1.0;
	var playClapsP1:Bool = false;
	var playClapsP2:Bool = false;
	var playMetronome:Bool = false;
	var iconNoteBop:Bool = true;
	var lastBeatTick:Int = -1;
	var clappedNotes:Array<String> = [];
	var boppedNotes:Array<String> = [];
	var lastMustHit:Null<Bool> = null;
	var iconBaseScale:Float = 44 / 150;
	var iconTweenLeft:FlxTween = null;
	var iconTweenRight:FlxTween = null;

	// State
	var curSection:Int = 0;
	var curSelectedNote:Array<Dynamic> = null;
	var quantIndex:Int = 3; // 16 = 1/16
	var zoomIndex:Int = 2; // 1.0x
	var zoomFactor:Float = 1.0;
	var snapEnabled:Bool = true;
	var showPrevNext:Bool = true;
	var showHelp:Bool = true;
	var waveformMode:Int = 0; // 0 = off, 1 = voices, 2 = inst
	var currentBPM:Float = 100;
	var statusTimer:Float = 0;

	// Undo / Redo & Clipboard
	var undoStack:Array<Array<Array<Array<Dynamic>>>> = [];
	var redoStack:Array<Array<Array<Array<Dynamic>>>> = [];
	var copiedNotes:Array<Array<Dynamic>> = [];

	// World objects (camGame)
	var bgBackdrop:FlxSprite;
	var prevGridBG:FlxSprite;
	var gridBG:FlxSprite;
	var nextGridBG:FlxSprite;
	var gridOverlayLines:FlxTypedGroup<FlxSprite>;
	var beatTexts:FlxTypedGroup<FlxText>;
	var waveformSprite:FlxSprite;
	var blackDivider:FlxSprite;
	var sectionTopLine:FlxSprite;
	var sectionBotLine:FlxSprite;
	var curRenderedSustains:FlxTypedGroup<FlxSprite>;
	var curRenderedNotes:FlxTypedGroup<Note>;
	var curRenderedBadges:FlxTypedGroup<FlxText>;
	var eventMarkers:FlxTypedGroup<FlxSprite>;
	var eventTexts:FlxTypedGroup<FlxText>;
	var selectedHighlight:FlxSprite;
	var dummyArrow:FlxSprite;
	var strumLine:FlxSprite;
	var laneFlashes:FlxTypedGroup<FlxSprite>;
	var laneFlashTimers:Array<Float> = [0, 0, 0, 0, 0, 0, 0, 0];

	// Waveform buffers
	#if sys
	var instBuffer:AudioBuffer = null;
	var voicesBuffer:AudioBuffer = null;
	var instBytes:Bytes = null;
	var voicesBytes:Bytes = null;
	#end

	// HUD objects (camHUD)
	var topBarBG:FlxSprite;
	var laneHeaderTexts:FlxTypedGroup<FlxText>;
	var infoText:FlxText;
	var quantText:FlxText;
	var statusText:FlxText;
	var helpText:FlxText;
	var sectionProgressBG:FlxSprite;
	var sectionProgressBar:FlxSprite;

	// UI Panel
	var UI_box:FlxUITabMenu;
	var inputTexts:Array<FlxUIInputText> = [];

	// Song tab controls
	var songTitleInput:FlxUIInputText;
	var checkVoices:FlxUICheckBox;
	var checkMuteInst:FlxUICheckBox;
	var checkMuteVocals:FlxUICheckBox;
	var stepperBPM:FlxUINumericStepper;
	var stepperSpeed:FlxUINumericStepper;
	var stepperPlaybackRate:FlxUINumericStepper;
	var stepperInstVol:FlxUINumericStepper;
	var stepperVocalVol:FlxUINumericStepper;
	var stepperShiftSec:FlxUINumericStepper;
	var stepperShiftStep:FlxUINumericStepper;
	var stepperShiftMs:FlxUINumericStepper;

	// Section tab controls
	var sectionInfoLabel:FlxText;
	var stepperSecLength:FlxUINumericStepper;
	var checkMustHit:FlxUICheckBox;
	var checkChangeBPM:FlxUICheckBox;
	var stepperSecBPM:FlxUINumericStepper;
	var checkCPUAlt:FlxUICheckBox;
	var checkPlayerAlt:FlxUICheckBox;
	var stepperCopyBack:FlxUINumericStepper;

	// Note tab controls
	var noteInfoLabel:FlxText;
	var stepperSusLength:FlxUINumericStepper;
	var checkNoteAlt:FlxUICheckBox;

	// Assets tab controls
	var p1DropDown:FlxUIDropDownMenu;
	var p2DropDown:FlxUIDropDownMenu;
	var gfDropDown:FlxUIDropDownMenu;
	var stageDropDown:FlxUIDropDownMenu;
	var noteStyleDropDown:FlxUIDropDownMenu;
	var charList:Array<String> = [];
	var gfList:Array<String> = [];
	var stageList:Array<String> = [];
	var noteStyleList:Array<String> = [];

	// Events & View tab controls
	var eventsDropDown:FlxUIDropDownMenu;
	var eventNameInput:FlxUIInputText;
	var eventTypeDropDown:FlxUIDropDownMenu;
	var eventValueInput:FlxUIInputText;
	var eventBeatInput:FlxUIInputText;
	var selectedEventIdx:Int = 0;
	var checkSnap:FlxUICheckBox;
	var checkClapsP1:FlxUICheckBox;
	var checkClapsP2:FlxUICheckBox;
	var checkMetronome:FlxUICheckBox;
	var checkIconBop:FlxUICheckBox;
	var checkGhostSec:FlxUICheckBox;
	var waveDropDown:FlxUIDropDownMenu;
	var quantDropDown:FlxUIDropDownMenu;
	var zoomDropDown:FlxUIDropDownMenu;

	var fromEditors:Bool = false;

	public function new(?fromEditors:Bool = false)
	{
		super();
		this.fromEditors = fromEditors;
	}

	override function create()
	{
		instance = this;
		FlxG.mouse.visible = true;

		if (FlxG.save.data.showHelp != null)
			showHelp = FlxG.save.data.showHelp;

		#if windows
		DiscordClient.changePresence("Chart Editor", null, null, true);
		#end

		// Dual camera setup
		camGame = new FlxCamera();
		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		FlxG.cameras.reset(camGame);
		FlxG.cameras.add(camHUD);
		FlxCamera.defaultCameras = [camGame];

		// Load or initialize song
		initSong();
		PlayState.SONG = _song;

		// Ensure at least one section and event
		if (_song.eventObjects == null || _song.eventObjects.length == 0)
			_song.eventObjects = [new Song.Event("Init BPM", 0, _song.bpm, "BPM Change")];
		if (_song.notes == null || _song.notes.length == 0)
			_song.notes = [makeEmptySection(16, true, false, false)];

		// Audio
		loadAudio(_song.song);
		rebuildTimings();
		ensureSongSectionsCoverAudio();
		recalculateAllSectionTimes();

		curSection = Std.int(FlxMath.bound(lastSection, 0, Math.max(0, _song.notes.length - 1)));
		Conductor.changeBPM(_song.bpm);
		currentBPM = _song.bpm;

		// Backdrop (fixed behind everything on camGame)
		bgBackdrop = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bgBackdrop.color = 0xFF262636;
		bgBackdrop.setGraphicSize(Std.int(FlxG.width * 1.1));
		bgBackdrop.updateHitbox();
		bgBackdrop.screenCenter();
		bgBackdrop.scrollFactor.set();
		bgBackdrop.antialiasing = FlxG.save.data.antialiasing;
		add(bgBackdrop);

		// Grid layers
		prevGridBG = new FlxSprite(GRID_X, 0);
		gridBG = new FlxSprite(GRID_X, 0);
		nextGridBG = new FlxSprite(GRID_X, 0);
		add(prevGridBG);
		add(gridBG);
		add(nextGridBG);

		waveformSprite = new FlxSprite(GRID_X, 0);
		waveformSprite.alpha = 0.55;
		add(waveformSprite);

		gridOverlayLines = new FlxTypedGroup<FlxSprite>();
		add(gridOverlayLines);

		beatTexts = new FlxTypedGroup<FlxText>();
		add(beatTexts);

		blackDivider = new FlxSprite(GRID_X + GRID_SIZE * 4 - 1, 0).makeGraphic(3, 640, 0xFF111118);
		add(blackDivider);

		sectionTopLine = new FlxSprite(GRID_X - 4, 0).makeGraphic(GRID_SIZE * 8 + 8, 4, FlxColor.YELLOW);
		sectionBotLine = new FlxSprite(GRID_X - 4, 0).makeGraphic(GRID_SIZE * 8 + 8, 4, FlxColor.YELLOW);
		add(sectionTopLine);
		add(sectionBotLine);

		eventMarkers = new FlxTypedGroup<FlxSprite>();
		eventTexts = new FlxTypedGroup<FlxText>();
		add(eventMarkers);
		add(eventTexts);

		laneFlashes = new FlxTypedGroup<FlxSprite>();
		for (i in 0...8)
		{
			var f = new FlxSprite(GRID_X + i * GRID_SIZE, 0).makeGraphic(GRID_SIZE, 10, NOTE_COLORS[i % 4]);
			f.alpha = 0;
			laneFlashes.add(f);
		}
		add(laneFlashes);

		dummyArrow = new FlxSprite(GRID_X, 0).makeGraphic(GRID_SIZE, GRID_SIZE, 0x66FFFFFF);
		dummyArrow.visible = false;
		add(dummyArrow);

		curRenderedSustains = new FlxTypedGroup<FlxSprite>();
		curRenderedNotes = new FlxTypedGroup<Note>();
		curRenderedBadges = new FlxTypedGroup<FlxText>();
		add(curRenderedSustains);
		add(curRenderedNotes);
		add(curRenderedBadges);

		selectedHighlight = new FlxSprite(GRID_X, 0).makeGraphic(GRID_SIZE, GRID_SIZE, 0xFF00FFFF);
		selectedHighlight.alpha = 0.35;
		selectedHighlight.visible = false;
		add(selectedHighlight);

		strumLine = new FlxSprite(GRID_X - 8, 0).makeGraphic(GRID_SIZE * 8 + 16, 4, FlxColor.WHITE);
		add(strumLine);

		camFollow = new FlxObject(FlxG.width * 0.5, 160, 2, 2);
		add(camFollow);
		camGame.follow(camFollow);

		// Fixed HUD header bar
		topBarBG = new FlxSprite(0, 0).makeGraphic(FlxG.width, 54, 0xCC12121B);
		topBarBG.scrollFactor.set();
		topBarBG.cameras = [camHUD];
		add(topBarBG);

		// Health icons in header (leftIcon = P1/BF, rightIcon = P2/Opp; tween smoothly when mustHitSection flips)
		leftIcon = new HealthIcon(safeIconName(_song.player1), false);
		rightIcon = new HealthIcon(safeIconName(_song.player2), false);
		leftIcon.scale.set(iconBaseScale, iconBaseScale);
		rightIcon.scale.set(iconBaseScale, iconBaseScale);
		leftIcon.updateHitbox();
		rightIcon.updateHitbox();
		var initMustHit = getCurrentSection() != null ? getCurrentSection().mustHitSection : true;
		lastMustHit = initMustHit;
		leftIcon.setPosition((initMustHit ? GRID_X + GRID_SIZE * 2 : GRID_X + GRID_SIZE * 6) - leftIcon.width / 2, 2);
		rightIcon.setPosition((initMustHit ? GRID_X + GRID_SIZE * 6 : GRID_X + GRID_SIZE * 2) - rightIcon.width / 2, 2);
		leftIcon.scrollFactor.set();
		rightIcon.scrollFactor.set();
		leftIcon.cameras = [camHUD];
		rightIcon.cameras = [camHUD];
		add(leftIcon);
		add(rightIcon);

		laneHeaderTexts = new FlxTypedGroup<FlxText>();
		var laneLabels = ["L", "D", "U", "R", "L", "D", "U", "R"];
		for (i in 0...8)
		{
			var lt = new FlxText(GRID_X + i * GRID_SIZE, 36, GRID_SIZE, laneLabels[i], 13);
			lt.setFormat("VCR OSD Mono", 13, NOTE_COLORS[i % 4], CENTER, OUTLINE, FlxColor.BLACK);
			lt.scrollFactor.set();
			lt.cameras = [camHUD];
			laneHeaderTexts.add(lt);
		}
		add(laneHeaderTexts);

		// Progress bar along bottom of screen
		sectionProgressBG = new FlxSprite(0, FlxG.height - 8).makeGraphic(FlxG.width, 8, 0xFF1A1A26);
		sectionProgressBG.scrollFactor.set();
		sectionProgressBG.cameras = [camHUD];
		add(sectionProgressBG);

		sectionProgressBar = new FlxSprite(0, FlxG.height - 8).makeGraphic(1, 8, 0xFF00E5FF);
		sectionProgressBar.scrollFactor.set();
		sectionProgressBar.cameras = [camHUD];
		add(sectionProgressBar);

		// Readout panel (middle column between grid and UI panel)
		infoText = new FlxText(500, 68, 320, "", 16);
		infoText.setFormat("VCR OSD Mono", 16, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		infoText.scrollFactor.set();
		infoText.cameras = [camHUD];
		add(infoText);

		quantText = new FlxText(500, 224, 320, "", 15);
		quantText.setFormat("VCR OSD Mono", 15, 0xFF7CE8FF, LEFT, OUTLINE, FlxColor.BLACK);
		quantText.scrollFactor.set();
		quantText.cameras = [camHUD];
		add(quantText);

		statusText = new FlxText(500, 290, 320, "", 15);
		statusText.setFormat("VCR OSD Mono", 15, FlxColor.LIME, LEFT, OUTLINE, FlxColor.BLACK);
		statusText.scrollFactor.set();
		statusText.cameras = [camHUD];
		add(statusText);

		var helpStr = "Shortcuts:\n"
			+ "Space : Play / Pause\n"
			+ "Click : Add / Delete Note\n"
			+ "Ctrl/Right-Click : Select Note\n"
			+ "1-8 : Place/Toggle at Playhead\n"
			+ "W/S / Wheel : Scrub (Shift free)\n"
			+ "A/D / Left/Right : Prev/Next Sec\n"
			+ "Q/E : Sustain -/+ (Shift beat)\n"
			+ "C : Flip Cam | V : Swap Sides\n"
			+ "Ctrl+Z / Y : Undo / Redo\n"
			+ "Ctrl+C / V : Copy / Paste Notes\n"
			+ "Ctrl+S : Save JSON\n"
			+ "Enter : Playtest (Shift = Here)\n"
			+ "F1 : Hide Help | ESC : Exit";
		helpText = new FlxText(500, 338, 330, helpStr, 13);
		helpText.setFormat("VCR OSD Mono", 13, 0xFFEEEEEE, LEFT, OUTLINE, FlxColor.BLACK);
		helpText.scrollFactor.set();
		helpText.cameras = [camHUD];
		helpText.visible = showHelp;
		add(helpText);

		// Build Tab Menu
		charList = EditorData.getCharacterList();
		if (charList.length == 0)
			charList = ['bf', 'dad', 'gf'];
		gfList = ['gf', 'gf-car', 'gf-christmas', 'gf-pixel'];
		try
		{
			var gfs = CoolUtil.coolTextFile(Paths.txt('data/gfVersionList'));
			if (gfs.length > 0)
				gfList = gfs;
		}
		catch (e:Dynamic) {}
		stageList = EditorData.getStageList();
		if (stageList.length == 0)
			stageList = ['stage'];
		noteStyleList = ['normal', 'pixel'];
		try
		{
			var ns = CoolUtil.coolTextFile(Paths.txt('data/noteStyleList'));
			if (ns.length > 0)
				noteStyleList = ns;
		}
		catch (e:Dynamic) {}

		var tabs = [
			{name: "Song", label: "Song"},
			{name: "Section", label: "Section"},
			{name: "Note", label: "Note"},
			{name: "Assets", label: "Assets"},
			{name: "View", label: "Events/View"}
		];
		UI_box = new FlxUITabMenu(null, tabs, true);
		UI_box.scrollFactor.set();
		UI_box.resize(420, 560);
		UI_box.x = FlxG.width - UI_box.width - 14;
		UI_box.y = 68;
		add(UI_box);

		addSongTab();
		addSectionTab();
		addNoteTab();
		addAssetsTab();
		addViewAndEventsTab();
		UI_box.cameras = [camHUD];

		// Seek to starting section and draw grid
		seekToSection(curSection);
		updateHeads();
		rebuildGrids();
		updateSectionNotes();
		updateSectionUI();
		updateNoteUI();
		updateEventUI();

		super.create();
	}

	function initSong():Void
	{
		if (PlayState.SONG != null)
		{
			#if sys
			if (PlayState.isSM)
			{
				_song = Song.conversionChecks(Song.loadFromJsonRAW(File.getContent(PlayState.pathToSm + "/converted.json")));
				return;
			}
			#end
			// Use PlayState.SONG directly if it's already in memory, or reload cleanly if possible
			_song = Song.conversionChecks(PlayState.SONG);
		}
		else
		{
			_song = {
				chartVersion: latestChartVersion,
				song: 'Test',
				notes: [],
				eventObjects: [],
				bpm: 120,
				needsVoices: true,
				player1: 'bf',
				player2: 'dad',
				gfVersion: 'gf',
				noteStyle: 'normal',
				stage: 'stage',
				speed: 1,
				validScore: false
			};
		}
	}

	function loadAudio(daSong:String):Void
	{
		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();
		if (vocals != null)
		{
			vocals.stop();
			FlxG.sound.list.remove(vocals);
			vocals = null;
		}

		#if sys
		instBuffer = null;
		voicesBuffer = null;
		instBytes = null;
		voicesBytes = null;

		if (PlayState.isSM && PlayState.sm != null)
		{
			var smAudioPath = PlayState.pathToSm + "/" + PlayState.sm.header.MUSIC;
			if (FileSystem.exists(smAudioPath))
			{
				var bytes = File.getBytes(smAudioPath);
				var sound = new Sound();
				sound.loadCompressedDataFromByteArray(bytes.getData(), bytes.length);
				FlxG.sound.playMusic(sound, 0.7);
			}
		}
		else
		#end
		{
			try
			{
				FlxG.sound.playMusic(Paths.inst(daSong), 0.7);
			}
			catch (e:Dynamic)
			{
				trace("Failed to load inst: " + e);
			}
		}

		#if sys
		if (!PlayState.isSM)
		#end
		{
			try
			{
				var voicePath = Paths.voices(daSong);
				if (OpenFlAssets.exists(voicePath))
				{
					vocals = new FlxSound().loadEmbedded(voicePath);
					FlxG.sound.list.add(vocals);
				}
			}
			catch (e:Dynamic)
			{
				trace("Failed to load vocals: " + e);
			}
		}

		if (FlxG.sound.music != null)
		{
			FlxG.sound.music.pause();
			FlxG.sound.music.onComplete = function()
			{
				if (vocals != null)
					vocals.pause();
				if (FlxG.sound.music != null)
					FlxG.sound.music.pause();
				clappedNotes = [];
			};
		}
		if (vocals != null)
			vocals.pause();

		#if sys
		// Lazily decode waveform bytes if available
		try
		{
			if (FlxG.sound.music != null)
			{
				@:privateAccess
				{
					var snd = FlxG.sound.music._sound;
					if (snd != null && snd.__buffer != null && snd.__buffer.data != null)
					{
						instBuffer = snd.__buffer;
						instBytes = instBuffer.data.toBytes();
					}
				}
			}
		}
		catch (e:Dynamic) {}
		try
		{
			if (vocals != null)
			{
				@:privateAccess
				{
					var vsnd = vocals._sound;
					if (vsnd != null && vsnd.__buffer != null && vsnd.__buffer.data != null)
					{
						voicesBuffer = vsnd.__buffer;
						voicesBytes = voicesBuffer.data.toBytes();
					}
				}
			}
		}
		catch (e:Dynamic) {}
		#end
	}

	function safeIconName(charName:String):String
	{
		if (charName == null || charName.trim().length == 0)
			return 'bf';
		var lookup = (charName != 'bf-pixel' && charName != 'bf-old') ? charName.split('-')[0] : charName;
		if (OpenFlAssets.exists(Paths.image('icons/icon-' + lookup)))
			return charName;
		return 'bf';
	}

	function updateHeads(instant:Bool = false):Void
	{
		if (leftIcon == null || rightIcon == null)
			return;
		var sec = getCurrentSection();
		var mustHit = sec != null ? sec.mustHitSection : true;
		var p1Char = safeIconName(_song.player1);
		var p2Char = safeIconName(_song.player2);

		if (leftIcon.char != p1Char)
		{
			leftIcon.char = p1Char;
			leftIcon.changeIcon(p1Char);
			leftIcon.scale.set(iconBaseScale, iconBaseScale);
			leftIcon.updateHitbox();
		}
		if (rightIcon.char != p2Char)
		{
			rightIcon.char = p2Char;
			rightIcon.changeIcon(p2Char);
			rightIcon.scale.set(iconBaseScale, iconBaseScale);
			rightIcon.updateHitbox();
		}

		var leftSlotX = GRID_X + GRID_SIZE * 2 - leftIcon.width / 2;
		var rightSlotX = GRID_X + GRID_SIZE * 6 - leftIcon.width / 2;
		var p1TargetX = mustHit ? leftSlotX : rightSlotX;
		var p2TargetX = mustHit ? rightSlotX : leftSlotX;

		if (instant || lastMustHit == null)
		{
			if (iconTweenLeft != null)
				iconTweenLeft.cancel();
			if (iconTweenRight != null)
				iconTweenRight.cancel();
			leftIcon.x = p1TargetX;
			rightIcon.x = p2TargetX;
			lastMustHit = mustHit;
		}
		else if (lastMustHit != mustHit)
		{
			lastMustHit = mustHit;
			if (iconTweenLeft != null)
				iconTweenLeft.cancel();
			if (iconTweenRight != null)
				iconTweenRight.cancel();
			iconTweenLeft = FlxTween.tween(leftIcon, {x: p1TargetX}, 0.28, {ease: FlxEase.expoOut});
			iconTweenRight = FlxTween.tween(rightIcon, {x: p2TargetX}, 0.28, {ease: FlxEase.expoOut});
		}
	}

	function bopIcon(icon:HealthIcon):Void
	{
		if (icon == null)
			return;
		var target = iconBaseScale * 1.32;
		icon.scale.set(target, target);
	}

	// =========================================================================
	// UI TABS
	// =========================================================================

	function addSongTab():Void
	{
		var tab = new FlxUI(null, UI_box);
		tab.name = "Song";

		var titleLabel = new FlxText(12, 10, 0, "Song Title:");
		songTitleInput = new FlxUIInputText(12, 26, 200, _song.song, 10);
		inputTexts.push(songTitleInput);

		checkVoices = new FlxUICheckBox(226, 24, null, null, "Has Vocals", 120);
		checkVoices.checked = _song.needsVoices;
		checkVoices.callback = function()
		{
			_song.needsVoices = checkVoices.checked;
		};

		var bpmLabel = new FlxText(12, 60, 0, "Base BPM:");
		stepperBPM = new FlxUINumericStepper(12, 76, 1, _song.bpm, 1, 1000, 1);
		stepperBPM.name = 'song_bpm';

		var speedLabel = new FlxText(140, 60, 0, "Scroll Speed:");
		stepperSpeed = new FlxUINumericStepper(140, 76, 0.1, _song.speed, 0.1, 10, 2);
		stepperSpeed.name = 'song_speed';

		var rateLabel = new FlxText(270, 60, 0, "Playback Rate:");
		stepperPlaybackRate = new FlxUINumericStepper(270, 76, 0.1, speed, 0.2, 3.0, 2);
		stepperPlaybackRate.name = 'playback_rate';

		var instVolLabel = new FlxText(12, 112, 0, "Inst Vol:");
		stepperInstVol = new FlxUINumericStepper(12, 128, 0.1, FlxG.sound.music != null ? FlxG.sound.music.volume : 0.7, 0, 1.5, 1);
		stepperInstVol.name = 'inst_vol';

		var vocVolLabel = new FlxText(140, 112, 0, "Vocal Vol:");
		stepperVocalVol = new FlxUINumericStepper(140, 128, 0.1, vocals != null ? vocals.volume : 1.0, 0, 1.5, 1);
		stepperVocalVol.name = 'vocal_vol';

		checkMuteInst = new FlxUICheckBox(12, 160, null, null, "Mute Inst", 100);
		checkMuteInst.callback = function()
		{
			if (FlxG.sound.music != null)
				FlxG.sound.music.volume = checkMuteInst.checked ? 0 : stepperInstVol.value;
		};

		checkMuteVocals = new FlxUICheckBox(140, 160, null, null, "Mute Vocals", 120);
		checkMuteVocals.callback = function()
		{
			if (vocals != null)
				vocals.volume = checkMuteVocals.checked ? 0 : stepperVocalVol.value;
		};

		var saveBtn = new FlxButton(12, 200, "Save JSON", function() saveChartJson());
		var loadBtn = new FlxButton(112, 200, "Load JSON", function() loadChartJsonDialog());
		var autosaveBtn = new FlxButton(212, 200, "Load Auto", function() loadAutosave());
		var reloadAudioBtn = new FlxButton(312, 200, "Reload Aud", function()
		{
			loadAudio(songTitleInput.text.trim());
			setStatus("Audio reloaded");
		});

		var playtestBtn = new FlxButton(12, 236, "Play Song", function() startPlaytest(false));
		var playHereBtn = new FlxButton(112, 236, "Play Section", function() startPlaytest(true));
		var resetChartBtn = new FlxButton(212, 236, "Clear Chart", function()
		{
			pushUndo();
			for (sec in _song.notes)
				sec.sectionNotes = [];
			curSelectedNote = null;
			updateSectionNotes();
			autosaveSong();
			setStatus("Cleared entire chart (Ctrl+Z to undo)");
		});

		// Shift notes section
		var shiftTitle = new FlxText(12, 290, 0, "Shift All Notes Forward / Backward:");
		var sSecLabel = new FlxText(12, 314, 0, "Sections:");
		stepperShiftSec = new FlxUINumericStepper(12, 330, 1, 0, -100, 100, 0);
		var sStepLabel = new FlxText(120, 314, 0, "Steps:");
		stepperShiftStep = new FlxUINumericStepper(120, 330, 1, 0, -1000, 1000, 0);
		var sMsLabel = new FlxText(228, 314, 0, "ms:");
		stepperShiftMs = new FlxUINumericStepper(228, 330, 10, 0, -10000, 10000, 0);

		var shiftBtn = new FlxButton(12, 366, "Shift Notes", function()
		{
			shiftAllNotes(Std.int(stepperShiftSec.value), Std.int(stepperShiftStep.value), stepperShiftMs.value);
		});

		var undoBtn = new FlxButton(12, 420, "Undo (Ctrl+Z)", function() undo());
		var redoBtn = new FlxButton(112, 420, "Redo (Ctrl+Y)", function() redo());
		var exitBtn = new FlxButton(212, 420, "Exit (ESC)", function() exitChartEditor());

		var tip = new FlxText(12, 466, 390,
			"Tip: Chart autosaves after every edit. Press Enter to playtest from the start or Shift+Enter to playtest from the current section.",
			12);
		tip.color = 0xFFCCCCCC;

		tab.add(titleLabel);
		tab.add(songTitleInput);
		tab.add(checkVoices);
		tab.add(bpmLabel);
		tab.add(stepperBPM);
		tab.add(speedLabel);
		tab.add(stepperSpeed);
		tab.add(rateLabel);
		tab.add(stepperPlaybackRate);
		tab.add(instVolLabel);
		tab.add(stepperInstVol);
		tab.add(vocVolLabel);
		tab.add(stepperVocalVol);
		tab.add(checkMuteInst);
		tab.add(checkMuteVocals);
		tab.add(saveBtn);
		tab.add(loadBtn);
		tab.add(autosaveBtn);
		tab.add(reloadAudioBtn);
		tab.add(playtestBtn);
		tab.add(playHereBtn);
		tab.add(resetChartBtn);
		tab.add(shiftTitle);
		tab.add(sSecLabel);
		tab.add(stepperShiftSec);
		tab.add(sStepLabel);
		tab.add(stepperShiftStep);
		tab.add(sMsLabel);
		tab.add(stepperShiftMs);
		tab.add(shiftBtn);
		tab.add(undoBtn);
		tab.add(redoBtn);
		tab.add(exitBtn);
		tab.add(tip);

		UI_box.addGroup(tab);
	}

	function addSectionTab():Void
	{
		var tab = new FlxUI(null, UI_box);
		tab.name = "Section";

		sectionInfoLabel = new FlxText(12, 10, 380, "Section 0", 14);
		sectionInfoLabel.color = 0xFF7CE8FF;

		var lenLabel = new FlxText(12, 40, 0, "Length (Steps):");
		stepperSecLength = new FlxUINumericStepper(12, 56, 4, 16, 4, 64, 0);
		stepperSecLength.name = 'sec_length';

		checkMustHit = new FlxUICheckBox(12, 92, null, null, "Must Hit Section (Camera on BF) [C]", 280);
		checkMustHit.callback = function()
		{
			var sec = getCurrentSection();
			if (sec != null)
			{
				sec.mustHitSection = checkMustHit.checked;
				updateHeads();
				rebuildGrids();
				updateSectionNotes();
			}
		};

		checkChangeBPM = new FlxUICheckBox(12, 122, null, null, "Change BPM at Section", 180);
		checkChangeBPM.callback = function()
		{
			var sec = getCurrentSection();
			if (sec != null)
			{
				sec.changeBPM = checkChangeBPM.checked;
				syncSectionBPMEvent(curSection, sec.changeBPM, stepperSecBPM.value);
			}
		};

		var bpmLabel = new FlxText(205, 122, 0, "Section BPM:");
		stepperSecBPM = new FlxUINumericStepper(285, 120, 1, _song.bpm, 1, 1000, 1);
		stepperSecBPM.name = 'sec_bpm';

		checkCPUAlt = new FlxUICheckBox(12, 156, null, null, "Opponent Alt Anim", 180);
		checkCPUAlt.callback = function()
		{
			var sec = getCurrentSection();
			if (sec != null)
				sec.CPUAltAnim = checkCPUAlt.checked;
		};

		checkPlayerAlt = new FlxUICheckBox(205, 156, null, null, "Player Alt Anim", 180);
		checkPlayerAlt.callback = function()
		{
			var sec = getCurrentSection();
			if (sec != null)
				sec.playerAltAnim = checkPlayerAlt.checked;
		};

		var copyLabel = new FlxText(12, 200, 0, "Copy from N sections back:");
		stepperCopyBack = new FlxUINumericStepper(12, 218, 1, 1, 1, 64, 0);
		var copyBtn = new FlxButton(115, 216, "Copy Section", function()
		{
			copySection(Std.int(stepperCopyBack.value));
		});

		var swapBtn = new FlxButton(12, 256, "Swap Sides (V)", function() swapSection());
		var mirrorBtn = new FlxButton(115, 256, "Mirror Lanes", function() mirrorSection());
		var clearBtn = new FlxButton(218, 256, "Clear Section", function() clearSection());

		var dupToNextBtn = new FlxButton(12, 292, "Copy to Next", function()
		{
			var nextIdx = curSection + 1;
			ensureSectionExists(nextIdx);
			var old = curSection;
			seekToSection(nextIdx);
			copySection(1);
			seekToSection(old);
			setStatus("Copied section " + old + " -> " + nextIdx);
		});
		var playHereBtn = new FlxButton(115, 292, "Play Here", function() startPlaytest(true));
		var prevSecBtn = new FlxButton(12, 336, "< Prev Sec", function() seekToSection(curSection - 1));
		var nextSecBtn = new FlxButton(115, 336, "Next Sec >", function() seekToSection(curSection + 1));

		var addSecBtn = new FlxButton(218, 336, "+ Add Section", function()
		{
			_song.notes.push(makeEmptySection(16, true, false, false));
			recalculateAllSectionTimes();
			setStatus("Added section #" + (_song.notes.length - 1));
		});

		tab.add(sectionInfoLabel);
		tab.add(lenLabel);
		tab.add(stepperSecLength);
		tab.add(checkMustHit);
		tab.add(checkChangeBPM);
		tab.add(bpmLabel);
		tab.add(stepperSecBPM);
		tab.add(checkCPUAlt);
		tab.add(checkPlayerAlt);
		tab.add(copyLabel);
		tab.add(stepperCopyBack);
		tab.add(copyBtn);
		tab.add(swapBtn);
		tab.add(mirrorBtn);
		tab.add(clearBtn);
		tab.add(dupToNextBtn);
		tab.add(playHereBtn);
		tab.add(prevSecBtn);
		tab.add(nextSecBtn);
		tab.add(addSecBtn);

		UI_box.addGroup(tab);
	}

	function addNoteTab():Void
	{
		var tab = new FlxUI(null, UI_box);
		tab.name = "Note";

		noteInfoLabel = new FlxText(12, 12, 390, "No note selected.\nCtrl+Click or Right-Click a note to select it.", 13);
		noteInfoLabel.color = 0xFFDDDDDD;

		var susLabel = new FlxText(12, 86, 0, "Sustain Length (ms):");
		stepperSusLength = new FlxUINumericStepper(12, 104, 25, 0, 0, 30000, 0);
		stepperSusLength.name = 'note_sus';

		var susMinus = new FlxButton(130, 102, "-1 Step (Q)", function() changeNoteSustain(-stepCrochetAt(curSection)));
		var susPlus = new FlxButton(230, 102, "+1 Step (E)", function() changeNoteSustain(stepCrochetAt(curSection)));

		checkNoteAlt = new FlxUICheckBox(12, 144, null, null, "Alt Animation Note", 200);
		checkNoteAlt.callback = function()
		{
			if (curSelectedNote != null)
			{
				pushUndo();
				curSelectedNote[3] = checkNoteAlt.checked;
				updateSectionNotes();
				autosaveSong();
			}
		};

		var delBtn = new FlxButton(12, 184, "Delete Note", function()
		{
			if (curSelectedNote != null)
			{
				pushUndo();
				removeNoteData(curSelectedNote);
				curSelectedNote = null;
				updateNoteUI();
				updateSectionNotes();
				autosaveSong();
			}
		});

		var copySelBtn = new FlxButton(12, 226, "Copy Sec Notes", function() copyCurrentSectionToClipboard());
		var pasteBtn = new FlxButton(115, 226, "Paste Notes", function() pasteClipboardIntoCurrentSection());

		var undoBtn = new FlxButton(12, 266, "Undo (Ctrl+Z)", function() undo());
		var redoBtn = new FlxButton(115, 266, "Redo (Ctrl+Y)", function() redo());

		var noteTips = new FlxText(12, 316, 390,
			"Controls:\n- Click empty grid cell to place note.\n- Click existing note to delete it.\n- Right-Click or Ctrl+Click a note to select it.\n- Press 1-8 to place/toggle notes at the playhead.\n- Use Q/E to shrink/grow sustain by 1 step.\n- Hold Shift + Q/E to adjust by 1 full beat.",
			12);
		noteTips.color = 0xFFCCCCCC;

		tab.add(noteInfoLabel);
		tab.add(susLabel);
		tab.add(stepperSusLength);
		tab.add(susMinus);
		tab.add(susPlus);
		tab.add(checkNoteAlt);
		tab.add(delBtn);
		tab.add(copySelBtn);
		tab.add(pasteBtn);
		tab.add(undoBtn);
		tab.add(redoBtn);
		tab.add(noteTips);

		UI_box.addGroup(tab);
	}

	function addAssetsTab():Void
	{
		var tab = new FlxUI(null, UI_box);
		tab.name = "Assets";

		var p1Label = new FlxText(12, 10, 0, "Player 1 (BF):");
		var p2Label = new FlxText(210, 10, 0, "Player 2 (Opponent):");
		var gfLabel = new FlxText(12, 82, 0, "Girlfriend:");
		var stLabel = new FlxText(210, 82, 0, "Stage:");
		var nsLabel = new FlxText(12, 154, 0, "Note Skin:");

		var editorJumpLabel = new FlxText(12, 232, 0, "Quick Jump to Other Editors:");
		var openOffBtn = new FlxButton(12, 254, "Offset Ed.", function()
		{
			PlayState.SONG = _song;
			FlxG.switchState(new AnimationDebug(_song.player2, true));
		});
		var openCharBtn = new FlxButton(112, 254, "Char Ed.", function()
		{
			PlayState.SONG = _song;
			FlxG.switchState(new CharacterEditorState(_song.player1, true));
		});
		var openStageBtn = new FlxButton(212, 254, "Stage Ed.", function()
		{
			PlayState.SONG = _song;
			FlxG.switchState(new StageEditorState(_song.stage, _song.gfVersion, _song.player1, _song.player2, true));
		});

		// Add dropdowns bottom-to-top so popups draw cleanly over lower controls
		noteStyleDropDown = new FlxUIDropDownMenu(12, 170, FlxUIDropDownMenu.makeStrIdLabelArray(noteStyleList, true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < noteStyleList.length)
				_song.noteStyle = noteStyleList[idx];
		});
		noteStyleDropDown.selectedLabel = _song.noteStyle != null ? _song.noteStyle : 'normal';

		stageDropDown = new FlxUIDropDownMenu(210, 98, FlxUIDropDownMenu.makeStrIdLabelArray(stageList, true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < stageList.length)
				_song.stage = stageList[idx];
		});
		stageDropDown.selectedLabel = _song.stage != null ? _song.stage : 'stage';

		gfDropDown = new FlxUIDropDownMenu(12, 98, FlxUIDropDownMenu.makeStrIdLabelArray(gfList, true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < gfList.length)
				_song.gfVersion = gfList[idx];
		});
		gfDropDown.selectedLabel = _song.gfVersion != null ? _song.gfVersion : 'gf';

		p2DropDown = new FlxUIDropDownMenu(210, 26, FlxUIDropDownMenu.makeStrIdLabelArray(charList, true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < charList.length)
			{
				_song.player2 = charList[idx];
				updateHeads();
			}
		});
		p2DropDown.selectedLabel = _song.player2;

		p1DropDown = new FlxUIDropDownMenu(12, 26, FlxUIDropDownMenu.makeStrIdLabelArray(charList, true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < charList.length)
			{
				_song.player1 = charList[idx];
				updateHeads();
			}
		});
		p1DropDown.selectedLabel = _song.player1;

		tab.add(p1Label);
		tab.add(p2Label);
		tab.add(gfLabel);
		tab.add(stLabel);
		tab.add(nsLabel);
		tab.add(editorJumpLabel);
		tab.add(openOffBtn);
		tab.add(openCharBtn);
		tab.add(openStageBtn);
		tab.add(noteStyleDropDown);
		tab.add(stageDropDown);
		tab.add(gfDropDown);
		tab.add(p2DropDown);
		tab.add(p1DropDown);

		UI_box.addGroup(tab);
	}

	function addViewAndEventsTab():Void
	{
		var tab = new FlxUI(null, UI_box);
		tab.name = "View";

		var snapLabel = new FlxText(12, 8, 0, "Snap Quant:");
		var zoomLabel = new FlxText(155, 8, 0, "Grid Zoom:");
		var waveLabel = new FlxText(280, 8, 0, "Waveform:");

		checkSnap = new FlxUICheckBox(12, 56, null, null, "Enable Snap (Shift overrides)", 220);
		checkSnap.checked = snapEnabled;
		checkSnap.callback = function() snapEnabled = checkSnap.checked;

		checkGhostSec = new FlxUICheckBox(235, 56, null, null, "Show Prev/Next", 160);
		checkGhostSec.checked = showPrevNext;
		checkGhostSec.callback = function()
		{
			showPrevNext = checkGhostSec.checked;
			rebuildGrids();
			updateSectionNotes();
		};

		checkClapsP1 = new FlxUICheckBox(12, 86, null, null, "Hitsound P1 (BF)", 150);
		checkClapsP1.checked = playClapsP1;
		checkClapsP1.callback = function() playClapsP1 = checkClapsP1.checked;

		checkClapsP2 = new FlxUICheckBox(165, 86, null, null, "Hitsound P2 (Dad)", 150);
		checkClapsP2.checked = playClapsP2;
		checkClapsP2.callback = function() playClapsP2 = checkClapsP2.checked;

		checkMetronome = new FlxUICheckBox(12, 114, null, null, "Metronome Tick", 150);
		checkMetronome.checked = playMetronome;
		checkMetronome.callback = function() playMetronome = checkMetronome.checked;

		checkIconBop = new FlxUICheckBox(165, 114, null, null, "Icon Note Bop", 150);
		checkIconBop.checked = iconNoteBop;
		checkIconBop.callback = function() iconNoteBop = checkIconBop.checked;

		// Divider for Song Events
		var evHeader = new FlxText(12, 152, 380, "--- Song Events (BPM / Scroll Speed) ---", 13);
		evHeader.color = 0xFF7CE8FF;

		var evListLabel = new FlxText(12, 178, 0, "Events:");
		var evNameLabel = new FlxText(12, 232, 0, "Event Name:");
		eventNameInput = new FlxUIInputText(12, 248, 180, "", 10);
		inputTexts.push(eventNameInput);

		var evTypeLabel = new FlxText(205, 232, 0, "Type:");
		var evValLabel = new FlxText(12, 286, 0, "Value (BPM or Speed):");
		eventValueInput = new FlxUIInputText(12, 302, 180, "120", 10);
		inputTexts.push(eventValueInput);

		var evBeatLabel = new FlxText(205, 286, 0, "Beat Position:");
		eventBeatInput = new FlxUIInputText(205, 302, 120, "0", 10);
		inputTexts.push(eventBeatInput);

		var useCurBeatBtn = new FlxButton(330, 300, "Cur", function()
		{
			eventBeatInput.text = Std.string(HelperFunctions.truncateFloat(curDecimalBeat, 2));
		});

		var evAddBtn = new FlxButton(12, 342, "Add Event", function()
		{
			var beatVal = EditorData.safeParseFloat(eventBeatInput.text, curDecimalBeat);
			var valNum = EditorData.safeParseFloat(eventValueInput.text, _song.bpm);
			var eType = eventTypeDropDown.selectedLabel;
			var eName = eventNameInput.text.trim();
			if (eName.length == 0)
				eName = eType + " @ " + HelperFunctions.truncateFloat(beatVal, 2);
			_song.eventObjects.push(new Song.Event(eName, beatVal, valNum, eType));
			selectedEventIdx = _song.eventObjects.length - 1;
			rebuildTimings();
			recalculateAllSectionTimes();
			updateEventUI();
			rebuildGrids();
			updateSectionNotes();
			setStatus("Added event: " + eName);
		});

		var evSaveBtn = new FlxButton(112, 342, "Update Ev", function()
		{
			if (selectedEventIdx >= 0 && selectedEventIdx < _song.eventObjects.length)
			{
				var ev = _song.eventObjects[selectedEventIdx];
				ev.name = eventNameInput.text.trim().length > 0 ? eventNameInput.text.trim() : ev.name;
				ev.type = eventTypeDropDown.selectedLabel;
				ev.value = EditorData.safeParseFloat(eventValueInput.text, ev.value);
				ev.position = EditorData.safeParseFloat(eventBeatInput.text, ev.position);
				if (selectedEventIdx == 0 && ev.type == "BPM Change")
				{
					_song.bpm = ev.value;
					stepperBPM.value = ev.value;
				}
				rebuildTimings();
				recalculateAllSectionTimes();
				updateEventUI();
				rebuildGrids();
				updateSectionNotes();
				setStatus("Updated event: " + ev.name);
			}
		});

		var evRemBtn = new FlxButton(212, 342, "Remove Ev", function()
		{
			if (selectedEventIdx > 0 && selectedEventIdx < _song.eventObjects.length)
			{
				var removed = _song.eventObjects[selectedEventIdx].name;
				_song.eventObjects.splice(selectedEventIdx, 1);
				if (selectedEventIdx >= _song.eventObjects.length)
					selectedEventIdx = _song.eventObjects.length - 1;
				rebuildTimings();
				recalculateAllSectionTimes();
				updateEventUI();
				rebuildGrids();
				updateSectionNotes();
				setStatus("Removed event: " + removed);
			}
			else
			{
				setStatus("Cannot remove initial BPM event!");
			}
		});

		// Add dropdowns last
		eventTypeDropDown = new FlxUIDropDownMenu(205, 248, FlxUIDropDownMenu.makeStrIdLabelArray(["BPM Change", "Scroll Speed Change"], true));

		eventsDropDown = new FlxUIDropDownMenu(12, 194, FlxUIDropDownMenu.makeStrIdLabelArray([""], true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < _song.eventObjects.length)
			{
				selectedEventIdx = idx;
				fillEventInputs();
			}
		});

		var waveOpts = ["Off", "Vocals", "Inst"];
		waveDropDown = new FlxUIDropDownMenu(280, 24, FlxUIDropDownMenu.makeStrIdLabelArray(waveOpts, true), function(val:String)
		{
			waveformMode = Std.parseInt(val);
			drawSectionWaveform();
		});
		waveDropDown.selectedLabel = waveOpts[waveformMode];

		var zoomLabels:Array<String> = [];
		for (z in ZOOM_LIST)
			zoomLabels.push(z + "x");
		zoomDropDown = new FlxUIDropDownMenu(155, 24, FlxUIDropDownMenu.makeStrIdLabelArray(zoomLabels, true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < ZOOM_LIST.length)
			{
				zoomIndex = idx;
				zoomFactor = ZOOM_LIST[idx];
				rebuildGrids();
				updateSectionNotes();
			}
		});
		zoomDropDown.selectedLabel = zoomFactor + "x";

		var quantLabels:Array<String> = [];
		for (q in QUANT_LIST)
			quantLabels.push("1/" + q);
		quantDropDown = new FlxUIDropDownMenu(12, 24, FlxUIDropDownMenu.makeStrIdLabelArray(quantLabels, true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < QUANT_LIST.length)
				quantIndex = idx;
		});
		quantDropDown.selectedLabel = "1/" + QUANT_LIST[quantIndex];

		tab.add(snapLabel);
		tab.add(zoomLabel);
		tab.add(waveLabel);
		tab.add(checkSnap);
		tab.add(checkGhostSec);
		tab.add(checkClapsP1);
		tab.add(checkClapsP2);
		tab.add(checkMetronome);
		tab.add(checkIconBop);
		tab.add(evHeader);
		tab.add(evListLabel);
		tab.add(evNameLabel);
		tab.add(eventNameInput);
		tab.add(evTypeLabel);
		tab.add(evValLabel);
		tab.add(eventValueInput);
		tab.add(evBeatLabel);
		tab.add(eventBeatInput);
		tab.add(useCurBeatBtn);
		tab.add(evAddBtn);
		tab.add(evSaveBtn);
		tab.add(evRemBtn);
		tab.add(eventTypeDropDown);
		tab.add(eventsDropDown);
		tab.add(waveDropDown);
		tab.add(zoomDropDown);
		tab.add(quantDropDown);

		UI_box.addGroup(tab);
	}

	// =========================================================================
	// TIMING & SECTION MATH
	// =========================================================================

	function rebuildTimings():Void
	{
		TimingStruct.clearTimings();

		// Ensure events sorted by beat position
		_song.eventObjects.sort(function(a, b)
		{
			if (a.position < b.position)
				return -1;
			if (a.position > b.position)
				return 1;
			return 0;
		});

		var currentIndex:Int = 0;
		for (ev in _song.eventObjects)
		{
			if (ev.type == "BPM Change")
			{
				var bpmVal = ev.value > 0 ? ev.value : _song.bpm;
				TimingStruct.addTiming(ev.position, bpmVal, Math.POSITIVE_INFINITY, 0);
				if (currentIndex != 0)
				{
					var prev = TimingStruct.AllTimings[currentIndex - 1];
					prev.endBeat = ev.position;
					prev.length = (prev.endBeat - prev.startBeat) / (prev.bpm / 60);
					var step = ((60 / prev.bpm) * 1000) / 4;
					TimingStruct.AllTimings[currentIndex].startStep = prev.startStep + Math.floor((prev.length * 1000) / step);
					TimingStruct.AllTimings[currentIndex].startTime = prev.startTime + prev.length;
				}
				currentIndex++;
			}
		}

		if (TimingStruct.AllTimings.length == 0)
			TimingStruct.addTiming(0, _song.bpm > 0 ? _song.bpm : 120, Math.POSITIVE_INFINITY, 0);
	}

	function recalculateAllSectionTimes():Void
	{
		var cumBeat:Float = 0;
		for (i in 0..._song.notes.length)
		{
			var sec = _song.notes[i];
			if (sec.lengthInSteps <= 0)
				sec.lengthInSteps = 16;
			var seg = TimingStruct.getTimingAtBeat(cumBeat);
			if (seg == null)
				seg = TimingStruct.AllTimings[TimingStruct.AllTimings.length - 1];
			var startSec = seg.startTime + (cumBeat - seg.startBeat) / (seg.bpm / 60);
			sec.startTime = startSec * 1000;
			sec.bpm = seg.bpm;
			if (i > 0)
				_song.notes[i - 1].endTime = sec.startTime;
			cumBeat += sec.lengthInSteps / 4.0;
		}
		if (_song.notes.length > 0)
		{
			var last = _song.notes[_song.notes.length - 1];
			var lastSeg = TimingStruct.getTimingAtBeat(cumBeat - (last.lengthInSteps / 4.0));
			var lastBpm = lastSeg != null ? lastSeg.bpm : _song.bpm;
			last.endTime = last.startTime + (last.lengthInSteps / 4.0) * (60000 / lastBpm);
		}
	}

	function ensureSongSectionsCoverAudio():Void
	{
		var songLen = (FlxG.sound.music != null && FlxG.sound.music.length > 0) ? FlxG.sound.music.length : 60000;
		recalculateAllSectionTimes();
		var safety:Int = 0;
		while (_song.notes.length == 0 || (_song.notes[_song.notes.length - 1].endTime < songLen && safety < 500))
		{
			_song.notes.push(makeEmptySection(16, true, false, false));
			recalculateAllSectionTimes();
			safety++;
		}
	}

	function ensureSectionExists(secIdx:Int):Void
	{
		while (_song.notes.length <= secIdx)
			_song.notes.push(makeEmptySection(16, true, false, false));
		recalculateAllSectionTimes();
	}

	function makeEmptySection(lengthInSteps:Int = 16, mustHit:Bool = true, cpuAlt:Bool = false, pAlt:Bool = false):SwagSection
	{
		return {
			startTime: 0,
			endTime: 0,
			lengthInSteps: lengthInSteps,
			bpm: _song.bpm,
			changeBPM: false,
			mustHitSection: mustHit,
			sectionNotes: [],
			typeOfSection: 0,
			altAnim: false,
			CPUAltAnim: cpuAlt,
			playerAltAnim: pAlt
		};
	}

	function getCurrentSection():SwagSection
	{
		if (_song.notes.length == 0)
			return null;
		var idx = Std.int(FlxMath.bound(curSection, 0, _song.notes.length - 1));
		return _song.notes[idx];
	}

	function sectionStartMs(secIdx:Int):Float
	{
		if (secIdx < 0 || secIdx >= _song.notes.length)
			return 0;
		return _song.notes[secIdx].startTime;
	}

	function sectionDurationMs(secIdx:Int):Float
	{
		if (secIdx < 0 || secIdx >= _song.notes.length)
			return 2000;
		var s = _song.notes[secIdx];
		var dur = s.endTime - s.startTime;
		if (dur <= 0 || !Math.isFinite(dur))
			return (s.lengthInSteps / 4.0) * (60000 / Math.max(1, s.bpm > 0 ? s.bpm : _song.bpm));
		return dur;
	}

	function stepCrochetAt(secIdx:Int):Float
	{
		var s = (secIdx >= 0 && secIdx < _song.notes.length) ? _song.notes[secIdx] : null;
		var bpm = (s != null && s.bpm > 0) ? s.bpm : _song.bpm;
		return (60000 / Math.max(1, bpm)) / 4.0;
	}

	function getSectionHeight(secIdx:Int):Float
	{
		if (secIdx < 0 || secIdx >= _song.notes.length)
			return 0;
		return _song.notes[secIdx].lengthInSteps * GRID_SIZE * zoomFactor;
	}

	function getYInSection(strumTime:Float, secIdx:Int):Float
	{
		var start = sectionStartMs(secIdx);
		var dur = sectionDurationMs(secIdx);
		return FlxMath.remapToRange(strumTime, start, start + dur, 0, getSectionHeight(secIdx));
	}

	function getStrumTimeFromY(y:Float, secIdx:Int):Float
	{
		var start = sectionStartMs(secIdx);
		var dur = sectionDurationMs(secIdx);
		return FlxMath.remapToRange(y, 0, getSectionHeight(secIdx), start, start + dur);
	}

	function getSectionIndexByTime(ms:Float):Int
	{
		for (i in 0..._song.notes.length)
		{
			if (ms >= _song.notes[i].startTime && ms < _song.notes[i].endTime)
				return i;
		}
		if (_song.notes.length > 0 && ms >= _song.notes[_song.notes.length - 1].endTime)
			return _song.notes.length - 1;
		return 0;
	}

	function snapTime(ms:Float, secIdx:Int, floorMode:Bool = true):Float
	{
		var start = sectionStartMs(secIdx);
		var dur = sectionDurationMs(secIdx);
		var steps = _song.notes[secIdx].lengthInSteps;
		var quant = QUANT_LIST[quantIndex];
		var cellsInSection = steps * (quant / 16.0);
		var norm = (ms - start) / dur;
		var cell = floorMode ? Math.floor(norm * cellsInSection) : Math.round(norm * cellsInSection);
		return start + (cell / cellsInSection) * dur;
	}

	function syncSectionBPMEvent(secIdx:Int, enabled:Bool, bpmVal:Float):Void
	{
		var beatStart:Float = 0;
		for (i in 0...secIdx)
			beatStart += _song.notes[i].lengthInSteps / 4.0;

		var existingIdx:Int = -1;
		for (i in 0..._song.eventObjects.length)
		{
			if (_song.eventObjects[i].type == "BPM Change" && Math.abs(_song.eventObjects[i].position - beatStart) < 0.01)
			{
				existingIdx = i;
				break;
			}
		}

		if (enabled)
		{
			if (existingIdx >= 0)
				_song.eventObjects[existingIdx].value = bpmVal;
			else
				_song.eventObjects.push(new Song.Event("Sec " + secIdx + " BPM", beatStart, bpmVal, "BPM Change"));
		}
		else if (existingIdx > 0)
		{
			_song.eventObjects.splice(existingIdx, 1);
		}

		rebuildTimings();
		recalculateAllSectionTimes();
		updateEventUI();
		rebuildGrids();
		updateSectionNotes();
	}

	// =========================================================================
	// GRID, WAVEFORM & NOTE RENDERING
	// =========================================================================

	function makeGridSprite(target:FlxSprite, steps:Int, cellHeight:Int, alphaVal:Float):Void
	{
		var h = Std.int(Math.max(1, steps * cellHeight));
		var w = GRID_SIZE * 8;
		target.makeGraphic(w, h, 0xFF242433, true);
		var lightCol:Int = 0xFF303044;
		var rect = new Rectangle(0, 0, GRID_SIZE, cellHeight);
		for (row in 0...steps)
		{
			for (col in 0...8)
			{
				if ((row + col) % 2 == 0)
				{
					rect.setTo(col * GRID_SIZE, row * cellHeight, GRID_SIZE, cellHeight);
					target.pixels.fillRect(rect, lightCol);
				}
			}
		}
		target.dirty = true;
		target.alpha = alphaVal;
	}

	function rebuildGrids():Void
	{
		var cellH = Std.int(Math.max(8, Math.round(GRID_SIZE * zoomFactor)));
		var curSec = getCurrentSection();
		if (curSec == null)
			return;

		var curH = curSec.lengthInSteps * cellH;
		makeGridSprite(gridBG, curSec.lengthInSteps, cellH, 0.92);
		gridBG.setPosition(GRID_X, 0);

		// Prev ghost section
		if (showPrevNext && curSection > 0)
		{
			var prevSec = _song.notes[curSection - 1];
			var prevH = prevSec.lengthInSteps * cellH;
			makeGridSprite(prevGridBG, prevSec.lengthInSteps, cellH, 0.42);
			prevGridBG.setPosition(GRID_X, -prevH);
			prevGridBG.visible = true;
		}
		else
		{
			prevGridBG.visible = false;
		}

		// Next ghost section
		if (showPrevNext && curSection + 1 < _song.notes.length)
		{
			var nextSec = _song.notes[curSection + 1];
			makeGridSprite(nextGridBG, nextSec.lengthInSteps, cellH, 0.42);
			nextGridBG.setPosition(GRID_X, curH);
			nextGridBG.visible = true;
		}
		else
		{
			nextGridBG.visible = false;
		}

		// Beat lines & left-side beat numbers
		while (gridOverlayLines.members.length > 0)
		{
			var l = gridOverlayLines.members[0];
			l.destroy();
			gridOverlayLines.remove(l, true);
		}
		while (beatTexts.members.length > 0)
		{
			var t = beatTexts.members[0];
			t.destroy();
			beatTexts.remove(t, true);
		}

		var startBeat:Float = 0;
		for (i in 0...curSection)
			startBeat += _song.notes[i].lengthInSteps / 4.0;

		var stepIdx:Int = 0;
		while (stepIdx <= curSec.lengthInSteps)
		{
			if (stepIdx % 4 == 0)
			{
				var yPos = stepIdx * cellH;
				var line = new FlxSprite(GRID_X, yPos).makeGraphic(GRID_SIZE * 8, 2, 0x99FFFFFF);
				gridOverlayLines.add(line);

				if (stepIdx < curSec.lengthInSteps)
				{
					var bTxt = new FlxText(GRID_X - 58, yPos - 8, 52, Std.string(startBeat + (stepIdx / 4)), 13);
					bTxt.setFormat("VCR OSD Mono", 13, 0xFFBBBBDD, RIGHT, OUTLINE, FlxColor.BLACK);
					beatTexts.add(bTxt);
				}
			}
			stepIdx += 4;
		}

		// Divider & section borders
		var topY = prevGridBG.visible ? prevGridBG.y : 0;
		var botY = nextGridBG.visible ? (nextGridBG.y + nextGridBG.height) : curH;
		blackDivider.makeGraphic(3, Std.int(Math.max(1, botY - topY)), 0xFF000000);
		blackDivider.setPosition(GRID_X + GRID_SIZE * 4 - 1, topY);

		sectionTopLine.setPosition(GRID_X - 4, -2);
		sectionBotLine.setPosition(GRID_X - 4, curH - 2);

		// Event markers inside current section
		while (eventMarkers.members.length > 0)
		{
			var m = eventMarkers.members[0];
			m.destroy();
			eventMarkers.remove(m, true);
		}
		while (eventTexts.members.length > 0)
		{
			var et = eventTexts.members[0];
			et.destroy();
			eventTexts.remove(et, true);
		}

		var endBeat = startBeat + (curSec.lengthInSteps / 4.0);
		for (ev in _song.eventObjects)
		{
			if (ev.position >= startBeat && ev.position < endBeat)
			{
				var evY = ((ev.position - startBeat) * 4) * cellH;
				var mk = new FlxSprite(GRID_X - 10, evY - 2).makeGraphic(GRID_SIZE * 8 + 14, 3, ev.type == "BPM Change" ? FlxColor.ORANGE : FlxColor.LIME);
				mk.alpha = 0.7;
				eventMarkers.add(mk);

				var lbl = new FlxText(GRID_X - 140, evY - 9, 126, ev.type == "BPM Change" ? ("BPM " + ev.value) : ("SPD " + ev.value), 12);
				lbl.setFormat("VCR OSD Mono", 12, ev.type == "BPM Change" ? FlxColor.ORANGE : FlxColor.LIME, RIGHT, OUTLINE, FlxColor.BLACK);
				eventTexts.add(lbl);
			}
		}

		drawSectionWaveform();
	}

	function drawSectionWaveform():Void
	{
		#if sys
		if (waveformMode == 0)
		{
			waveformSprite.visible = false;
			return;
		}
		var buf = waveformMode == 1 ? voicesBuffer : instBuffer;
		var bytes = waveformMode == 1 ? voicesBytes : instBytes;
		if (buf == null || bytes == null || buf.bitsPerSample != 16 || buf.sampleRate <= 0 || buf.channels <= 0)
		{
			waveformSprite.visible = false;
			return;
		}

		var curSec = getCurrentSection();
		if (curSec == null)
			return;

		var w = GRID_SIZE * 8;
		var h = Std.int(Math.max(16, getSectionHeight(curSection)));
		waveformSprite.makeGraphic(w, h, FlxColor.TRANSPARENT, true);
		waveformSprite.setPosition(GRID_X, 0);
		waveformSprite.visible = true;

		var col:FlxColor = waveformMode == 1 ? 0xFF00E5FF : 0xFFFF55AA;
		var startMs = sectionStartMs(curSection);
		var durMs = sectionDurationMs(curSection);
		var bytesPerFrame = buf.channels * 2;
		var totalFrames = Math.floor(bytes.length / bytesPerFrame);
		var halfW = w * 0.5;

		for (py in 0...h)
		{
			var tMs = startMs + (py / h) * durMs;
			var frameStart = Math.floor((tMs / 1000.0) * buf.sampleRate);
			var frameEnd = Math.floor(((tMs + (durMs / h)) / 1000.0) * buf.sampleRate);
			if (frameStart < 0 || frameStart >= totalFrames)
				continue;
			if (frameEnd <= frameStart)
				frameEnd = frameStart + 1;
			if (frameEnd > totalFrames)
				frameEnd = totalFrames;

			var stride = Std.int(Math.max(1, Math.floor((frameEnd - frameStart) / 16)));
			var peak:Float = 0;
			var f = frameStart;
			while (f < frameEnd)
			{
				var pos = f * bytesPerFrame;
				if (pos + 1 < bytes.length)
				{
					var sample:Int = bytes.getUInt16(pos);
					if (sample >= 32768)
						sample -= 65536;
					var amp = Math.abs(sample / 32768.0);
					if (amp > peak)
						peak = amp;
				}
				f += stride;
			}
			var barW = peak * (w * 0.45);
			if (barW > 1)
				waveformSprite.pixels.fillRect(new Rectangle(halfW - barW, py, barW * 2, 1), col);
		}
		waveformSprite.dirty = true;
		#else
		waveformSprite.visible = false;
		#end
	}

	function updateSectionNotes():Void
	{
		while (curRenderedNotes.members.length > 0)
		{
			var n = curRenderedNotes.members[0];
			n.destroy();
			curRenderedNotes.remove(n, true);
		}
		while (curRenderedSustains.members.length > 0)
		{
			var s = curRenderedSustains.members[0];
			s.destroy();
			curRenderedSustains.remove(s, true);
		}
		while (curRenderedBadges.members.length > 0)
		{
			var b = curRenderedBadges.members[0];
			b.destroy();
			curRenderedBadges.remove(b, true);
		}

		selectedHighlight.visible = false;

		if (showPrevNext && curSection > 0)
			renderNotesForSection(curSection - 1, prevGridBG.y, 0.42);

		renderNotesForSection(curSection, 0, 1.0);

		if (showPrevNext && curSection + 1 < _song.notes.length)
			renderNotesForSection(curSection + 1, nextGridBG.y, 0.42);
	}

	function renderNotesForSection(secIdx:Int, yOffset:Float, alphaVal:Float):Void
	{
		var sec = _song.notes[secIdx];
		if (sec == null)
			return;

		var secH = getSectionHeight(secIdx);
		var secDur = sectionDurationMs(secIdx);
		var noteSize = Std.int(Math.min(GRID_SIZE, Math.max(18, GRID_SIZE * zoomFactor)));

		for (noteArr in sec.sectionNotes)
		{
			if (noteArr == null || noteArr.length < 2)
				continue;
			var strum:Float = noteArr[0];
			var rawLane:Int = Std.int(noteArr[1]);
			if (rawLane < 0 || rawLane > 7)
				continue;
			var susMs:Float = noteArr.length >= 3 && noteArr[2] != null ? noteArr[2] : 0;
			var isAlt:Bool = noteArr.length >= 4 && noteArr[3] == true;
			var beatVal:Float = noteArr.length >= 5 && noteArr[4] != null ? noteArr[4] : TimingStruct.getBeatFromTime(strum);

			var noteY = yOffset + getYInSection(strum, secIdx);
			var noteX = GRID_X + rawLane * GRID_SIZE;

			if (susMs > 0)
			{
				var susPx = (susMs / secDur) * secH;
				if (susPx > 2)
				{
					var susCol = NOTE_COLORS[rawLane % 4];
					var susVis = new FlxSprite(noteX + (GRID_SIZE * 0.5) - 4, noteY + (noteSize * 0.5)).makeGraphic(8, Std.int(susPx), susCol);
					susVis.alpha = alphaVal * 0.72;
					curRenderedSustains.add(susVis);

					var cap = new FlxSprite(noteX + (GRID_SIZE * 0.5) - 6, noteY + (noteSize * 0.5) + susPx - 4).makeGraphic(12, 6, susCol);
					cap.alpha = alphaVal * 0.9;
					curRenderedSustains.add(cap);
				}
			}

			var note = new Note(strum, rawLane % 4, null, false, true, isAlt, beatVal);
			note.rawNoteData = rawLane;
			note.sustainLength = susMs;
			note.setGraphicSize(noteSize, noteSize);
			note.updateHitbox();
			note.setPosition(noteX + (GRID_SIZE - noteSize) * 0.5, noteY);
			note.alpha = alphaVal;
			curRenderedNotes.add(note);

			if (isAlt)
			{
				var badge = new FlxText(noteX, noteY + 2, GRID_SIZE, "ALT", 9);
				badge.setFormat("VCR OSD Mono", 9, FlxColor.YELLOW, CENTER, OUTLINE, FlxColor.BLACK);
				badge.alpha = alphaVal;
				curRenderedBadges.add(badge);
			}

			if (curSelectedNote == noteArr)
			{
				selectedHighlight.setGraphicSize(GRID_SIZE, noteSize);
				selectedHighlight.updateHitbox();
				selectedHighlight.setPosition(noteX, noteY);
				selectedHighlight.visible = true;
			}
		}
	}

	// =========================================================================
	// EDITING ACTIONS & UNDO/REDO
	// =========================================================================

	function snapshotNotes():Array<Array<Array<Dynamic>>>
	{
		var snap:Array<Array<Array<Dynamic>>> = [];
		for (sec in _song.notes)
		{
			var sCopy:Array<Array<Dynamic>> = [];
			for (n in sec.sectionNotes)
				sCopy.push(n.copy());
			snap.push(sCopy);
		}
		return snap;
	}

	function restoreNotes(snap:Array<Array<Array<Dynamic>>>):Void
	{
		for (i in 0...Std.int(Math.min(_song.notes.length, snap.length)))
		{
			var restored:Array<Array<Dynamic>> = [];
			for (n in snap[i])
				restored.push(n.copy());
			_song.notes[i].sectionNotes = restored;
		}
		curSelectedNote = null;
		updateNoteUI();
		updateSectionNotes();
		autosaveSong();
	}

	function pushUndo():Void
	{
		undoStack.push(snapshotNotes());
		if (undoStack.length > MAX_UNDO)
			undoStack.shift();
		redoStack = [];
	}

	function undo():Void
	{
		if (undoStack.length == 0)
		{
			setStatus("Nothing to undo");
			return;
		}
		redoStack.push(snapshotNotes());
		restoreNotes(undoStack.pop());
		setStatus("Undo");
	}

	function redo():Void
	{
		if (redoStack.length == 0)
		{
			setStatus("Nothing to redo");
			return;
		}
		undoStack.push(snapshotNotes());
		restoreNotes(redoStack.pop());
		setStatus("Redo");
	}

	function toggleOrAddNoteAt(strum:Float, rawLane:Int):Void
	{
		if (rawLane < 0 || rawLane > 7)
			return;
		var targetSecIdx = getSectionIndexByTime(strum);
		var sec = _song.notes[targetSecIdx];
		if (sec == null)
			return;

		// Check if a note already exists at same lane and close time
		var tol = Math.max(8, stepCrochetAt(targetSecIdx) * 0.25);
		for (n in sec.sectionNotes)
		{
			if (Std.int(n[1]) == rawLane && Math.abs(n[0] - strum) <= tol)
			{
				pushUndo();
				sec.sectionNotes.remove(n);
				if (curSelectedNote == n)
					curSelectedNote = null;
				updateNoteUI();
				updateSectionNotes();
				autosaveSong();
				return;
			}
		}

		pushUndo();
		var newNote:Array<Dynamic> = [strum, rawLane, 0, false, TimingStruct.getBeatFromTime(strum)];
		sec.sectionNotes.push(newNote);
		curSelectedNote = newNote;
		updateNoteUI();
		updateSectionNotes();
		autosaveSong();
	}

	function removeNoteData(target:Array<Dynamic>):Void
	{
		for (sec in _song.notes)
		{
			if (sec.sectionNotes.remove(target))
				return;
		}
	}

	function changeNoteSustain(deltaMs:Float):Void
	{
		if (curSelectedNote == null)
		{
			setStatus("Select a note first (Right/Ctrl+Click)");
			return;
		}
		pushUndo();
		var curSus:Float = curSelectedNote.length >= 3 && curSelectedNote[2] != null ? curSelectedNote[2] : 0;
		var nextSus = Math.max(0, curSus + deltaMs);
		curSelectedNote[2] = nextSus;
		updateNoteUI();
		updateSectionNotes();
		autosaveSong();
	}

	function copySection(backCount:Int):Void
	{
		var srcIdx = curSection - backCount;
		var dst = getCurrentSection();
		if (dst == null || srcIdx < 0 || srcIdx >= _song.notes.length)
		{
			setStatus("Invalid source section!");
			return;
		}
		var src = _song.notes[srcIdx];
		pushUndo();
		var srcStart = sectionStartMs(srcIdx);
		var dstStart = sectionStartMs(curSection);
		for (n in src.sectionNotes)
		{
			var rel = n[0] - srcStart;
			var newTime = dstStart + rel;
			dst.sectionNotes.push([newTime, n[1], n[2], n.length >= 4 ? n[3] : false, TimingStruct.getBeatFromTime(newTime)]);
		}
		updateSectionNotes();
		autosaveSong();
		setStatus("Copied " + src.sectionNotes.length + " note(s) from sec " + srcIdx);
	}

	function copyCurrentSectionToClipboard():Void
	{
		var sec = getCurrentSection();
		if (sec == null)
			return;
		copiedNotes = [];
		var base = sectionStartMs(curSection);
		for (n in sec.sectionNotes)
			copiedNotes.push([n[0] - base, n[1], n[2], n.length >= 4 ? n[3] : false]);
		setStatus("Copied " + copiedNotes.length + " note(s)");
	}

	function pasteClipboardIntoCurrentSection():Void
	{
		var sec = getCurrentSection();
		if (sec == null || copiedNotes.length == 0)
		{
			setStatus("Clipboard is empty");
			return;
		}
		pushUndo();
		var base = sectionStartMs(curSection);
		for (n in copiedNotes)
		{
			var newTime = base + n[0];
			sec.sectionNotes.push([newTime, n[1], n[2], n[3], TimingStruct.getBeatFromTime(newTime)]);
		}
		updateSectionNotes();
		autosaveSong();
		setStatus("Pasted " + copiedNotes.length + " note(s)");
	}

	function swapSection():Void
	{
		var sec = getCurrentSection();
		if (sec == null)
			return;
		pushUndo();
		for (n in sec.sectionNotes)
		{
			var lane = Std.int(n[1]);
			if (lane >= 0 && lane < 4)
				n[1] = lane + 4;
			else if (lane >= 4 && lane < 8)
				n[1] = lane - 4;
		}
		updateSectionNotes();
		autosaveSong();
		setStatus("Swapped lanes (P1 <-> P2)");
	}

	function mirrorSection():Void
	{
		var sec = getCurrentSection();
		if (sec == null)
			return;
		pushUndo();
		for (n in sec.sectionNotes)
		{
			var lane = Std.int(n[1]);
			var side = lane >= 4 ? 4 : 0;
			var local = lane % 4;
			n[1] = side + (3 - local);
		}
		updateSectionNotes();
		autosaveSong();
		setStatus("Mirrored lanes (L<->R, D<->U)");
	}

	function clearSection():Void
	{
		var sec = getCurrentSection();
		if (sec == null)
			return;
		pushUndo();
		sec.sectionNotes = [];
		curSelectedNote = null;
		updateNoteUI();
		updateSectionNotes();
		autosaveSong();
		setStatus("Cleared section " + curSection);
	}

	function shiftAllNotes(measures:Int, steps:Int, ms:Float):Void
	{
		var deltaMs = ((measures * 16 + steps) * stepCrochetAt(curSection)) + ms;
		if (Math.abs(deltaMs) < 0.01)
			return;

		pushUndo();
		var allNotes:Array<Array<Dynamic>> = [];
		for (sec in _song.notes)
		{
			for (n in sec.sectionNotes)
			{
				var nt = Math.max(0, n[0] + deltaMs);
				n[0] = nt;
				n[4] = TimingStruct.getBeatFromTime(nt);
				allNotes.push(n);
			}
			sec.sectionNotes = [];
		}

		for (n in allNotes)
		{
			var idx = getSectionIndexByTime(n[0]);
			ensureSectionExists(idx);
			_song.notes[idx].sectionNotes.push(n);
		}

		updateSectionNotes();
		autosaveSong();
		setStatus("Shifted all notes by " + Math.round(deltaMs) + " ms");
	}

	// =========================================================================
	// NAVIGATION & SYNC
	// =========================================================================

	function seekToSection(secIdx:Int):Void
	{
		if (_song.notes.length == 0)
			return;
		curSection = Std.int(FlxMath.bound(secIdx, 0, _song.notes.length - 1));
		var targetMs = sectionStartMs(curSection);
		if (FlxG.sound.music != null)
		{
			FlxG.sound.music.pause();
			FlxG.sound.music.time = FlxMath.bound(targetMs, 0, Math.max(0, FlxG.sound.music.length));
		}
		if (vocals != null)
		{
			vocals.pause();
			vocals.time = FlxG.sound.music != null ? FlxG.sound.music.time : targetMs;
		}
		clappedNotes = [];
		boppedNotes = [];
		updateHeads();
		rebuildGrids();
		updateSectionNotes();
		updateSectionUI();
	}

	function updateSectionUI():Void
	{
		var sec = getCurrentSection();
		if (sec == null)
			return;
		if (sectionInfoLabel != null)
			sectionInfoLabel.text = "Section " + curSection + " / " + (_song.notes.length - 1) + "  (" + Math.round(sec.startTime) + " ms)";
		if (stepperSecLength != null)
			stepperSecLength.value = sec.lengthInSteps;
		if (checkMustHit != null)
			checkMustHit.checked = sec.mustHitSection;
		if (checkChangeBPM != null)
			checkChangeBPM.checked = sec.changeBPM;
		if (stepperSecBPM != null)
			stepperSecBPM.value = sec.bpm > 0 ? sec.bpm : _song.bpm;
		if (checkCPUAlt != null)
			checkCPUAlt.checked = sec.CPUAltAnim;
		if (checkPlayerAlt != null)
			checkPlayerAlt.checked = sec.playerAltAnim;
	}

	function updateNoteUI():Void
	{
		if (curSelectedNote == null)
		{
			if (noteInfoLabel != null)
				noteInfoLabel.text = "No note selected.\nCtrl+Click or Right-Click a note to select it.";
			if (stepperSusLength != null)
				stepperSusLength.value = 0;
			if (checkNoteAlt != null)
				checkNoteAlt.checked = false;
		}
		else
		{
			var lanes = ["L", "D", "U", "R"];
			var rawLane = Std.int(curSelectedNote[1]);
			var side = rawLane < 4 ? "Left" : "Right";
			if (noteInfoLabel != null)
				noteInfoLabel.text = "Selected Note:\nTime: " + Math.round(curSelectedNote[0]) + " ms  |  Lane: " + side + " " + lanes[rawLane % 4]
					+ "\nBeat: " + HelperFunctions.truncateFloat(curSelectedNote.length >= 5 && curSelectedNote[4] != null ? curSelectedNote[4] : TimingStruct.getBeatFromTime(curSelectedNote[0]), 2);
			if (stepperSusLength != null)
				stepperSusLength.value = curSelectedNote.length >= 3 && curSelectedNote[2] != null ? curSelectedNote[2] : 0;
			if (checkNoteAlt != null)
				checkNoteAlt.checked = curSelectedNote.length >= 4 && curSelectedNote[3] == true;
		}
	}

	function updateEventUI():Void
	{
		if (eventsDropDown == null)
			return;
		var names:Array<String> = [];
		for (ev in _song.eventObjects)
			names.push(ev.name);
		if (names.length == 0)
			names.push("");
		eventsDropDown.setData(FlxUIDropDownMenu.makeStrIdLabelArray(names, true));
		if (selectedEventIdx >= _song.eventObjects.length)
			selectedEventIdx = Math.floor(Math.max(0, _song.eventObjects.length - 1));
		fillEventInputs();
	}

	function fillEventInputs():Void
	{
		if (selectedEventIdx < 0 || selectedEventIdx >= _song.eventObjects.length)
			return;
		var ev = _song.eventObjects[selectedEventIdx];
		if (eventsDropDown != null)
			eventsDropDown.selectedLabel = ev.name;
		if (eventNameInput != null)
			eventNameInput.text = ev.name;
		if (eventTypeDropDown != null)
			eventTypeDropDown.selectedLabel = ev.type;
		if (eventValueInput != null)
			eventValueInput.text = Std.string(ev.value);
		if (eventBeatInput != null)
			eventBeatInput.text = Std.string(ev.position);
	}

	// =========================================================================
	// EVENTS / SAVE / LOAD / PLAYTEST
	// =========================================================================

	override function getEvent(id:String, sender:Dynamic, data:Dynamic, ?params:Array<Dynamic>)
	{
		if (id == FlxUINumericStepper.CHANGE_EVENT && (sender is FlxUINumericStepper))
		{
			var st:FlxUINumericStepper = cast sender;
			switch (st.name)
			{
				case 'song_bpm':
					_song.bpm = Math.max(1, st.value);
					if (_song.eventObjects.length > 0 && _song.eventObjects[0].type == "BPM Change")
						_song.eventObjects[0].value = _song.bpm;
					rebuildTimings();
					recalculateAllSectionTimes();
					rebuildGrids();
					updateSectionNotes();
					updateEventUI();
				case 'song_speed':
					_song.speed = Math.max(0.1, st.value);
				case 'playback_rate':
					speed = FlxMath.bound(st.value, 0.2, 3.0);
				case 'inst_vol':
					if (FlxG.sound.music != null && !checkMuteInst.checked)
						FlxG.sound.music.volume = st.value;
				case 'vocal_vol':
					if (vocals != null && !checkMuteVocals.checked)
						vocals.volume = st.value;
				case 'sec_length':
					var sec = getCurrentSection();
					if (sec != null)
					{
						sec.lengthInSteps = Std.int(Math.max(4, st.value));
						recalculateAllSectionTimes();
						rebuildGrids();
						updateSectionNotes();
						updateSectionUI();
					}
				case 'sec_bpm':
					var sec = getCurrentSection();
					if (sec != null && sec.changeBPM)
						syncSectionBPMEvent(curSection, true, st.value);
				case 'note_sus':
					if (curSelectedNote != null)
					{
						curSelectedNote[2] = Math.max(0, st.value);
						updateSectionNotes();
						autosaveSong();
					}
			}
		}
	}

	function autosaveSong():Void
	{
		FlxG.save.data.autosave = Json.stringify({"song": _song});
		FlxG.save.flush();
	}

	function loadAutosave():Void
	{
		if (FlxG.save.data.autosave == null)
		{
			setStatus("No autosave found");
			return;
		}
		try
		{
			PlayState.SONG = Song.parseJSONshit(FlxG.save.data.autosave);
			_song = Song.conversionChecks(PlayState.SONG);
			rebuildTimings();
			recalculateAllSectionTimes();
			rebuildGrids();
			updateSectionNotes();
			updateSectionUI();
			updateEventUI();
			setStatus("Loaded autosave!");
		}
		catch (e:Dynamic)
		{
			setStatus("Failed to load autosave");
		}
	}

	function saveChartJson():Void
	{
		if (songTitleInput != null && songTitleInput.text.trim().length > 0)
			_song.song = songTitleInput.text.trim();
		var diffArray = ["-easy", "", "-hard"];
		var diffSuffix = (PlayState.storyDifficulty >= 0 && PlayState.storyDifficulty < diffArray.length) ? diffArray[PlayState.storyDifficulty] : "";
		var jsonStr = Json.stringify({"song": _song}, null, "  ");
		if (jsonStr != null && jsonStr.length > 0)
		{
			_saveFile = new FileReference();
			_saveFile.addEventListener(Event.COMPLETE, onSaveComplete);
			_saveFile.addEventListener(Event.CANCEL, onSaveCancel);
			_saveFile.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
			_saveFile.save(jsonStr, _song.song.toLowerCase().replace(" ", "-") + diffSuffix + ".json");
		}
	}

	function loadChartJsonDialog():Void
	{
		_loadFile = new FileReference();
		_loadFile.addEventListener(Event.SELECT, onLoadSelect);
		_loadFile.addEventListener(Event.CANCEL, onLoadCancel);
		_loadFile.addEventListener(IOErrorEvent.IO_ERROR, onLoadError);
		_loadFile.browse([new FileFilter("Chart JSON (*.json)", "*.json")]);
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
			_song = Song.conversionChecks(Song.loadFromJsonRAW(raw));
			PlayState.SONG = _song;
			curSection = 0;
			curSelectedNote = null;
			undoStack = [];
			redoStack = [];
			loadAudio(_song.song);
			rebuildTimings();
			ensureSongSectionsCoverAudio();
			recalculateAllSectionTimes();
			if (songTitleInput != null)
				songTitleInput.text = _song.song;
			if (stepperBPM != null)
				stepperBPM.value = _song.bpm;
			if (stepperSpeed != null)
				stepperSpeed.value = _song.speed;
			updateHeads();
			rebuildGrids();
			updateSectionNotes();
			updateSectionUI();
			updateNoteUI();
			updateEventUI();
			setStatus("Loaded chart: " + _song.song);
		}
		catch (e:Dynamic)
		{
			setStatus("Invalid chart JSON!");
		}
		cleanupLoadFile();
	}

	function onLoadCancel(_):Void cleanupLoadFile();
	function onLoadError(_):Void { setStatus("Failed to load JSON"); cleanupLoadFile(); }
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

	function onSaveComplete(_):Void { setStatus("Saved chart JSON!"); cleanupSaveFile(); }
	function onSaveCancel(_):Void cleanupSaveFile();
	function onSaveError(_):Void { setStatus("Error saving chart!"); cleanupSaveFile(); }
	function cleanupSaveFile():Void
	{
		if (_saveFile == null)
			return;
		_saveFile.removeEventListener(Event.COMPLETE, onSaveComplete);
		_saveFile.removeEventListener(Event.CANCEL, onSaveCancel);
		_saveFile.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_saveFile = null;
	}

	function startPlaytest(fromCurrentSection:Bool):Void
	{
		if (songTitleInput != null && songTitleInput.text.trim().length > 0)
			_song.song = songTitleInput.text.trim();
		lastSection = curSection;
		PlayState.SONG = _song;
		PlayState.startTime = fromCurrentSection ? sectionStartMs(curSection) : 0;
		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();
		if (vocals != null)
			vocals.stop();
		FlxG.mouse.visible = false;
		LoadingState.loadAndSwitchState(new PlayState());
	}

	function exitChartEditor():Void
	{
		lastSection = curSection;
		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();
		if (vocals != null)
			vocals.stop();
		if (fromEditors || PlayState.SONG == null)
		{
			FlxG.switchState(new EditorsMenuState());
		}
		else
		{
			FlxG.mouse.visible = false;
			FlxG.switchState(new PlayState());
		}
	}

	function setStatus(msg:String):Void
	{
		if (statusText != null)
			statusText.text = msg;
		statusTimer = 3.0;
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

	// =========================================================================
	// UPDATE LOOP
	// =========================================================================

	override function update(elapsed:Float)
	{
		if (statusTimer > 0)
		{
			statusTimer -= elapsed;
			if (statusTimer <= 0 && statusText != null)
				statusText.text = "";
		}

		if (songTitleInput != null && songTitleInput.text.trim().length > 0)
			_song.song = songTitleInput.text.trim();

		// Sync Conductor & current BPM
		if (FlxG.sound.music != null)
		{
			Conductor.songPosition = FlxG.sound.music.time;

			// Safe OpenAL pitch control
			if (FlxG.sound.music.playing)
			{
				#if cpp
				@:privateAccess
				{
					try
					{
						if (FlxG.sound.music._channel != null && FlxG.sound.music._channel.__audioSource != null)
							lime.media.openal.AL.sourcef(FlxG.sound.music._channel.__audioSource.__backend.handle, lime.media.openal.AL.PITCH, speed);
						if (vocals != null && vocals._channel != null && vocals._channel.__audioSource != null)
							lime.media.openal.AL.sourcef(vocals._channel.__audioSource.__backend.handle, lime.media.openal.AL.PITCH, speed);
					}
					catch (e:Dynamic) {}
				}
				#end
			}
		}

		var seg = TimingStruct.getTimingAtTimestamp(Conductor.songPosition);
		if (seg != null && seg.bpm != currentBPM)
		{
			currentBPM = seg.bpm;
			Conductor.changeBPM(currentBPM, false);
		}

		// Auto-advance section during playback or scrubbing
		var newSecIdx = getSectionIndexByTime(Conductor.songPosition);
		if (newSecIdx != curSection)
		{
			curSection = newSecIdx;
			updateHeads();
			rebuildGrids();
			updateSectionNotes();
			updateSectionUI();
		}

		// Position strumLine & camera
		strumLine.y = getYInSection(Conductor.songPosition, curSection);
		camFollow.setPosition(FlxG.width * 0.5, strumLine.y + 160);

		// Progress bar
		if (FlxG.sound.music != null && FlxG.sound.music.length > 0)
		{
			var ratio = FlxMath.bound(Conductor.songPosition / FlxG.sound.music.length, 0, 1);
			sectionProgressBar.setGraphicSize(Std.int(Math.max(1, FlxG.width * ratio)), 8);
			sectionProgressBar.updateHitbox();
		}

		// Lane flash decay
		for (i in 0...8)
		{
			var fl = laneFlashes.members[i];
			fl.y = strumLine.y - 3;
			if (laneFlashTimers[i] > 0)
			{
				laneFlashTimers[i] -= elapsed;
				fl.alpha = Math.max(0, laneFlashTimers[i] * 5);
			}
		}

		// Smoothly decay icon bop scales back to base size
		if (leftIcon != null)
		{
			var sL = FlxMath.lerp(leftIcon.scale.x, iconBaseScale, FlxMath.bound(elapsed * 14, 0, 1));
			leftIcon.scale.set(sL, sL);
		}
		if (rightIcon != null)
		{
			var sR = FlxMath.lerp(rightIcon.scale.x, iconBaseScale, FlxMath.bound(elapsed * 14, 0, 1));
			rightIcon.scale.set(sR, sR);
		}

		// Hitsounds, Icon Note Bop & Metronome during playback
		if (FlxG.sound.music != null && FlxG.sound.music.playing)
		{
			var curSecObj = getCurrentSection();
			if (curSecObj != null && (playClapsP1 || playClapsP2 || iconNoteBop))
			{
				for (n in curSecObj.sectionNotes)
				{
					var lane = Std.int(n[1]);
					var isBF = curSecObj.mustHitSection ? (lane < 4) : (lane >= 4);
					var wantClap = isBF ? playClapsP1 : playClapsP2;
					if (n[0] <= Conductor.songPosition && n[0] >= Conductor.songPosition - 60)
					{
						var key = curSection + "_" + Math.round(n[0]) + "_" + lane;
						if (iconNoteBop && boppedNotes.indexOf(key) == -1)
						{
							boppedNotes.push(key);
							bopIcon(isBF ? leftIcon : rightIcon);
							laneFlashTimers[lane % 8] = 0.16;
						}
						if (wantClap && clappedNotes.indexOf(key) == -1)
						{
							clappedNotes.push(key);
							FlxG.sound.play(Paths.sound('SNAP'), 0.65);
							laneFlashTimers[lane % 8] = 0.16;
						}
					}
				}
			}

			if (playMetronome)
			{
				var beatInt = Math.floor(curDecimalBeat);
				if (beatInt != lastBeatTick && beatInt >= 0)
				{
					lastBeatTick = beatInt;
					FlxG.sound.play(Paths.sound('SNAP'), (beatInt % 4 == 0) ? 0.5 : 0.25);
				}
			}
		}

		// Update HUD readouts
		var totalSec = FlxG.sound.music != null ? FlxMath.roundDecimal(FlxG.sound.music.length / 1000, 2) : 0;
		var curSecTime = FlxMath.roundDecimal(Conductor.songPosition / 1000, 2);
		var secObj = getCurrentSection();
		infoText.text = "Time: " + curSecTime + "s / " + totalSec + "s\n"
			+ "Section: " + curSection + " / " + (_song.notes.length - 1) + "\n"
			+ "Beat: " + HelperFunctions.truncateFloat(curDecimalBeat, 2) + "  |  BPM: " + currentBPM + "\n"
			+ "Speed: " + HelperFunctions.truncateFloat(speed, 2) + "x  |  Zoom: " + zoomFactor + "x\n"
			+ "Notes in Sec: " + (secObj != null ? secObj.sectionNotes.length : 0) + "\n"
			+ "Undo/Redo: " + undoStack.length + " / " + redoStack.length;

		var effectiveSnap = FlxG.keys.pressed.SHIFT ? !snapEnabled : snapEnabled;
		quantText.text = "Snap: 1/" + QUANT_LIST[quantIndex] + " (" + (effectiveSnap ? "ON" : "OFF") + ")\n"
			+ "Cam: " + (secObj != null && secObj.mustHitSection ? _song.player1 + " (BF)" : _song.player2 + " (Opp)");

		// Mouse hover ghost arrow & placement
		var overUI = isMouseOverUI();
		var typing = isTyping();
		var worldMouse = FlxG.mouse.getWorldPosition(camGame);
		var curH = getSectionHeight(curSection);

		var inGrid = !overUI && worldMouse.x >= GRID_X && worldMouse.x < GRID_X + GRID_SIZE * 8 && worldMouse.y >= 0 && worldMouse.y < curH;

		if (inGrid)
		{
			var hoverLane = Std.int((worldMouse.x - GRID_X) / GRID_SIZE);
			var rawTime = getStrumTimeFromY(worldMouse.y, curSection);
			var snapT = effectiveSnap ? snapTime(rawTime, curSection, true) : rawTime;
			dummyArrow.visible = true;
			dummyArrow.setPosition(GRID_X + hoverLane * GRID_SIZE, getYInSection(snapT, curSection));

			if (FlxG.mouse.justPressedRight || (FlxG.mouse.justPressed && FlxG.keys.pressed.CONTROL))
			{
				// Select note under cursor
				var found:Array<Dynamic> = null;
				if (secObj != null)
				{
					var tol = Math.max(12, stepCrochetAt(curSection) * 0.45);
					for (n in secObj.sectionNotes)
					{
						if (Std.int(n[1]) == hoverLane && Math.abs(n[0] - rawTime) <= tol)
						{
							found = n;
							break;
						}
					}
				}
				curSelectedNote = found;
				updateNoteUI();
				updateSectionNotes();
			}
			else if (FlxG.mouse.justPressed)
			{
				// First check if directly clicking an existing note (even if off-grid)
				var clickedNote:Array<Dynamic> = null;
				if (secObj != null)
				{
					var tol = Math.max(14, stepCrochetAt(curSection) * 0.45);
					for (n in secObj.sectionNotes)
					{
						if (Std.int(n[1]) == hoverLane && Math.abs(n[0] - rawTime) <= tol)
						{
							clickedNote = n;
							break;
						}
					}
				}
				if (clickedNote != null)
				{
					pushUndo();
					removeNoteData(clickedNote);
					if (curSelectedNote == clickedNote)
						curSelectedNote = null;
					updateNoteUI();
					updateSectionNotes();
					autosaveSong();
				}
				else
				{
					toggleOrAddNoteAt(snapT, hoverLane);
				}
			}
		}
		else
		{
			dummyArrow.visible = false;
		}
		worldMouse.put();

		// Scroll wheel scrubbing (ignored over UI)
		if (!overUI && !typing && FlxG.mouse.wheel != 0 && FlxG.sound.music != null)
		{
			if (FlxG.keys.pressed.CONTROL)
			{
				zoomIndex = Std.int(FlxMath.bound(zoomIndex + (FlxG.mouse.wheel > 0 ? 1 : -1), 0, ZOOM_LIST.length - 1));
				zoomFactor = ZOOM_LIST[zoomIndex];
				zoomDropDown.selectedLabel = zoomFactor + "x";
				rebuildGrids();
				updateSectionNotes();
			}
			else
			{
				FlxG.sound.music.pause();
				if (vocals != null)
					vocals.pause();
				clappedNotes = [];

				var delta:Float;
				if (effectiveSnap)
					delta = -FlxG.mouse.wheel * (sectionDurationMs(curSection) / (_song.notes[curSection].lengthInSteps * (QUANT_LIST[quantIndex] / 16.0)));
				else
					delta = -FlxG.mouse.wheel * stepCrochetAt(curSection) * 0.5;

				FlxG.sound.music.time = FlxMath.bound(FlxG.sound.music.time + delta, 0, Math.max(0, FlxG.sound.music.length));
				if (vocals != null)
					vocals.time = FlxG.sound.music.time;
			}
		}

		if (FlxG.keys.justPressed.F1)
		{
			showHelp = !showHelp;
			FlxG.save.data.showHelp = showHelp;
			helpText.visible = showHelp;
		}

		if (!typing)
		{
			if (FlxG.keys.justPressed.ESCAPE)
			{
				exitChartEditor();
				return;
			}

			if (FlxG.keys.justPressed.ENTER)
			{
				startPlaytest(FlxG.keys.pressed.SHIFT);
				return;
			}

			// Save / Undo / Redo / Copy / Paste
			if (FlxG.keys.pressed.CONTROL)
			{
				if (FlxG.keys.justPressed.S)
					saveChartJson();
				if (FlxG.keys.justPressed.Z)
					undo();
				if (FlxG.keys.justPressed.Y)
					redo();
				if (FlxG.keys.justPressed.C)
					copyCurrentSectionToClipboard();
				if (FlxG.keys.justPressed.V)
					pasteClipboardIntoCurrentSection();
				if (FlxG.keys.justPressed.RIGHT)
				{
					quantIndex = Std.int(Math.min(QUANT_LIST.length - 1, quantIndex + 1));
					quantDropDown.selectedLabel = "1/" + QUANT_LIST[quantIndex];
				}
				if (FlxG.keys.justPressed.LEFT)
				{
					quantIndex = Std.int(Math.max(0, quantIndex - 1));
					quantDropDown.selectedLabel = "1/" + QUANT_LIST[quantIndex];
				}
			}
			else
			{
				// Play / Pause
				if (FlxG.keys.justPressed.SPACE && FlxG.sound.music != null)
				{
					if (FlxG.sound.music.playing)
					{
						FlxG.sound.music.pause();
						if (vocals != null)
							vocals.pause();
						clappedNotes = [];
					}
					else
					{
						if (vocals != null)
						{
							vocals.time = FlxG.sound.music.time;
							vocals.play();
						}
						FlxG.sound.music.play();
						lastBeatTick = -1;
					}
				}

				// Section jumps
				if (FlxG.keys.pressed.SHIFT)
				{
					if (FlxG.keys.justPressed.RIGHT)
					{
						speed = FlxMath.bound(speed + 0.1, 0.2, 3.0);
						stepperPlaybackRate.value = speed;
					}
					if (FlxG.keys.justPressed.LEFT)
					{
						speed = FlxMath.bound(speed - 0.1, 0.2, 3.0);
						stepperPlaybackRate.value = speed;
					}
				}
				else
				{
					if (FlxG.keys.justPressed.RIGHT || FlxG.keys.justPressed.D)
						seekToSection(curSection + 1);
					if (FlxG.keys.justPressed.LEFT || FlxG.keys.justPressed.A)
						seekToSection(curSection - 1);
				}

				// Smooth scrub with W / S
				if ((FlxG.keys.pressed.W || FlxG.keys.pressed.S) && FlxG.sound.music != null)
				{
					FlxG.sound.music.pause();
					if (vocals != null)
						vocals.pause();
					clappedNotes = [];
					var scrubRate:Float = FlxG.keys.pressed.SHIFT ? 1400 : 650;
					var dir:Float = FlxG.keys.pressed.W ? -1 : 1;
					FlxG.sound.music.time = FlxMath.bound(FlxG.sound.music.time + dir * scrubRate * elapsed, 0, Math.max(0, FlxG.sound.music.length));
					if (vocals != null)
						vocals.time = FlxG.sound.music.time;
				}

				// Sustain length edit
				var stepMs = stepCrochetAt(curSection) * (FlxG.keys.pressed.SHIFT ? 4 : 1);
				if (FlxG.keys.justPressed.E)
					changeNoteSustain(stepMs);
				if (FlxG.keys.justPressed.Q)
					changeNoteSustain(-stepMs);

				// Flip camera / swap sides
				if (FlxG.keys.justPressed.C && secObj != null)
				{
					secObj.mustHitSection = !secObj.mustHitSection;
					updateHeads();
					updateSectionUI();
				}
				if (FlxG.keys.justPressed.V)
					swapSection();

				// Delete selected note
				if (FlxG.keys.justPressed.DELETE && curSelectedNote != null)
				{
					pushUndo();
					removeNoteData(curSelectedNote);
					curSelectedNote = null;
					updateNoteUI();
					updateSectionNotes();
					autosaveSong();
				}

				// Cycle tabs
				if (FlxG.keys.justPressed.TAB)
				{
					var totalTabs = 5;
					UI_box.selected_tab = (UI_box.selected_tab + (FlxG.keys.pressed.SHIFT ? -1 : 1) + totalTabs) % totalTabs;
				}

				// Place/toggle notes via keys 1-8
				var keys = [
					FlxG.keys.justPressed.ONE,
					FlxG.keys.justPressed.TWO,
					FlxG.keys.justPressed.THREE,
					FlxG.keys.justPressed.FOUR,
					FlxG.keys.justPressed.FIVE,
					FlxG.keys.justPressed.SIX,
					FlxG.keys.justPressed.SEVEN,
					FlxG.keys.justPressed.EIGHT
				];
				for (i in 0...8)
				{
					if (keys[i])
					{
						var placeTime = effectiveSnap ? snapTime(Conductor.songPosition, curSection, false) : Conductor.songPosition;
						toggleOrAddNoteAt(placeTime, i);
						laneFlashTimers[i] = 0.16;
					}
				}
			}
		}

		super.update(elapsed);
	}
}
