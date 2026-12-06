package;

import flixel.addons.ui.FlxUIText;
import haxe.zip.Writer;
import Conductor.BPMChangeEvent;
import Section.SwagSection;
import Song.SwagSong;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.display.FlxGridOverlay;
import flixel.addons.ui.FlxInputText;
import flixel.addons.ui.FlxUI9SliceSprite;
import flixel.addons.ui.FlxUI;
import flixel.addons.ui.FlxUICheckBox;
import flixel.addons.ui.FlxUIDropDownMenu;
import flixel.addons.ui.FlxUIInputText;
import flixel.addons.ui.FlxUINumericStepper;
import flixel.addons.ui.FlxUITabMenu;
import flixel.addons.ui.FlxUITooltip.FlxUITooltipStyle;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.group.FlxGroup;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.system.FlxSound;
import flixel.text.FlxText;
import flixel.ui.FlxButton;
import flixel.ui.FlxSpriteButton;
import flixel.util.FlxColor;
import haxe.Json;
import lime.utils.Assets;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.events.IOErrorEvent;
import openfl.events.IOErrorEvent;
import openfl.media.Sound;
import openfl.net.FileReference;
import openfl.utils.ByteArray;

using StringTools;

class ChartingState extends MusicBeatState
{
	var _file:FileReference;

	var UI_box:FlxUITabMenu;

	/**
	 * Array of notes showing when each section STARTS in STEPS
	 * Usually rounded up??
	 */
	var curSection:Int = 0;

	public static var lastSection:Int = 0;

	var bpmTxt:FlxText;

	var strumLine:FlxSprite;
	var curSong:String = 'Dadbattle';
	var amountSteps:Int = 0;
	var bullshitUI:FlxGroup;
	var writingNotesText:FlxText;
	var highlight:FlxSprite;

	var GRID_SIZE:Int = 40;

	var dummyArrow:FlxSprite;

	var curRenderedNotes:FlxTypedGroup<Note>;
	var curRenderedSustains:FlxTypedGroup<FlxSprite>;

	var gridBG:FlxSprite;

	var _song:SwagSong;

	var typingShit:FlxInputText;
	var stageInput:FlxInputText;
	/*
	 * WILL BE THE CURRENT / LAST PLACED NOTE
	**/
	var curSelectedNote:Array<Dynamic>;
	var selectedNotes:Array<Array<Dynamic>> = [];

	var tempBpm:Int = 0;
	var gridBlackLine:FlxSprite;
	var vocals:FlxSound;

	var leftIcon:HealthIcon;
	var rightIcon:HealthIcon;

	private var lastNote:Note;

	// Editor tooling state
	var snapPresets:Array<Int> = [4, 8, 12, 16, 24, 32, 48, 64];
	var snapDiv:Int = 16;
	var playbackRate:Float = 1;
	var metronomeOn:Bool = false;
	var hitSoundsOn:Bool = false;
	var undoStack:Array<Array<Array<Dynamic>>> = [];
	var redoStack:Array<Array<Array<Dynamic>>> = [];
	var noteClipboard:Array<Array<Dynamic>> = [];
	var beatLines:FlxGroup;
	var selectHighlights:FlxTypedGroup<FlxSprite>;
	var hudPanel:FlxSprite;
	var infoTxt:FlxText;
	var helpTxt:FlxText;
	var statusTxt:FlxText;
	var statusTimer:Float = 0;
	var lastHitPos:Float = 0;
	var lastMetroBeat:Int = -1;
	var stepperSnap:FlxUINumericStepper;
	var stepperRate:FlxUINumericStepper;
	var waveform:EditorWaveform;
	var waveformOn:Bool = false;
	var loadedAudioSong:String;

	override function create()
	{
		FlxG.camera.bgColor = 0xFF14141F;
		curSection = lastSection;

		gridBG = FlxGridOverlay.create(GRID_SIZE, GRID_SIZE, GRID_SIZE * 8, GRID_SIZE * 16);
		add(gridBG);
		waveform = new EditorWaveform();
		waveform.visible = false;
		waveform.x = GRID_SIZE * 8 + 10;
		add(waveform);

		leftIcon = new HealthIcon('bf');
		rightIcon = new HealthIcon('dad');
		leftIcon.scrollFactor.set(1, 1);
		rightIcon.scrollFactor.set(1, 1);

		leftIcon.setGraphicSize(0, 45);
		rightIcon.setGraphicSize(0, 45);

		add(leftIcon);
		add(rightIcon);

		leftIcon.setPosition(0, -100);
		rightIcon.setPosition(gridBG.width / 2, -100);

		gridBlackLine = new FlxSprite(gridBG.x + gridBG.width / 2).makeGraphic(2, Std.int(gridBG.height), FlxColor.BLACK);
		add(gridBlackLine);

		beatLines = new FlxGroup();
		add(beatLines);

		selectHighlights = new FlxTypedGroup<FlxSprite>();

		curRenderedNotes = new FlxTypedGroup<Note>();
		curRenderedSustains = new FlxTypedGroup<FlxSprite>();

		if (PlayState.SONG != null)
			_song = PlayState.SONG;
		else
		{
			_song = {
				song: 'Test',
				notes: [],
				bpm: 150,
				needsVoices: true,
				player1: 'bf',
				player2: 'dad',
				speed: 1,
				validScore: false
			};
		}

		FlxG.mouse.visible = true;
		FlxG.save.bind('funkin', 'ninjamuffin99');

		tempBpm = _song.bpm;

		if (_song.notes.length == 0)
			addSection();
		curSection = Std.int(Math.max(0, Math.min(curSection, _song.notes.length - 1)));

		// sections = _song.notes;

		updateGrid();

		loadSong(_song.song);
		Conductor.changeBPM(_song.bpm);
		Conductor.mapBPMChanges(_song);

		hudPanel = new FlxSprite(970, 20).makeGraphic(300, 680, 0xCC000000);
		hudPanel.scrollFactor.set();
		add(hudPanel);

		bpmTxt = new FlxText(980, 30, 280, "", 14);
		bpmTxt.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		bpmTxt.scrollFactor.set();
		add(bpmTxt);

		helpTxt = new FlxText(980, 330, 280, "", 12);
		helpTxt.setFormat(Paths.font("vcr.ttf"), 13, 0xFFB0C4FF, LEFT, OUTLINE, FlxColor.BLACK);
		helpTxt.scrollFactor.set();
		helpTxt.text = "CONTROLS\n"
			+ "Left click: place/select note\n"
			+ "Right click: remove note\n"
			+ "Ctrl+click: multi-select\n"
			+ "Shift: free placement\n"
			+ "Space: play/pause\n"
			+ "A/D: section (Shift x4)\n"
			+ "W/S + Wheel: scrub\n"
			+ "Q/E: sustain -/+\n"
			+ "[ / ]: snap  - / +: rate\n"
			+ "M: metronome  H: hit sounds\n"
			+ "Ctrl+Z/Y: undo/redo\n"
			+ "Ctrl+C/V: copy/paste notes\n"
			+ "Ctrl+S: save  Del: delete sel.\n"
			+ "Home/End: song start/end\n"
			+ "Alt: write notes (Song tab)\n"
			+ "Tab: switch tabs  Enter: play";
		add(helpTxt);

		statusTxt = new FlxText(10, FlxG.height - 36, 600, "", 20);
		statusTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.YELLOW, LEFT, OUTLINE, FlxColor.BLACK);
		statusTxt.scrollFactor.set();
		statusTxt.alpha = 0;
		add(statusTxt);

		strumLine = new FlxSprite(0, 50).makeGraphic(Std.int(FlxG.width / 2), 4, 0xFFFF4466);
		add(strumLine);

		dummyArrow = new FlxSprite().makeGraphic(GRID_SIZE, GRID_SIZE);
		dummyArrow.alpha = 0.5;
		add(dummyArrow);

		var tabs = [
			{name: "Song", label: 'Song'},
			{name: "Section", label: 'Section'},
			{name: "Note", label: 'Note'},
			{name: "Tools", label: 'Tools'}
		];

		UI_box = new FlxUITabMenu(null, tabs, true);

		UI_box.resize(300, 400);
		UI_box.x = FlxG.width / 2;
		UI_box.y = 20;
		add(UI_box);

		addSongUI();
		addSectionUI();
		addNoteUI();
		addToolsUI();

		add(curRenderedNotes);
		add(curRenderedSustains);
		add(selectHighlights);

		updateGrid();

		super.create();
	}

	function addToolsUI():Void
	{
		var tab_group_tools = new FlxUI(null, UI_box);
		tab_group_tools.name = 'Tools';

		var snapLabel = new FlxText(10, 10, 0, "Snap (divisions per measure)", 8);
		stepperSnap = new FlxUINumericStepper(10, 25, 4, snapDiv, 4, 64, 0);
		stepperSnap.name = 'tools_snap';

		var rateLabel = new FlxText(10, 55, 0, "Playback rate", 8);
		stepperRate = new FlxUINumericStepper(10, 70, 0.1, 1, 0.25, 2, 2);
		stepperRate.name = 'tools_rate';

		var check_metro = new FlxUICheckBox(10, 100, null, null, "Metronome (M)", 120);
		check_metro.callback = function()
		{
			metronomeOn = check_metro.checked;
		};

		var check_hit = new FlxUICheckBox(10, 125, null, null, "Note hit sounds (H)", 140);
		check_hit.callback = function()
		{
			hitSoundsOn = check_hit.checked;
		};

		var undoBtn = new FlxButton(10, 160, "Undo", undo);
		var redoBtn = new FlxButton(100, 160, "Redo", redo);
		var mirrorBtn = new FlxButton(10, 190, "Mirror lanes", mirrorSection);
		var copyBtn = new FlxButton(100, 190, "Copy notes", copyNotes);
		var pasteBtn = new FlxButton(190, 190, "Paste notes", pasteNotes);
		var startBtn = new FlxButton(10, 220, "Song start", function()
		{
			resetSection(true);
		});
		var endBtn = new FlxButton(100, 220, "Song end", function()
		{
			changeSection(_song.notes.length - 1);
		});
		var clearSongBtn = new FlxButton(10, 250, "Clear song", function()
		{
			pushUndo();
			clearSong();
			showStatus("Cleared every section (Ctrl+Z to undo)");
		});
		var saveBtn = new FlxButton(100, 250, "Save JSON", function()
		{
			saveLevel();
		});
		var checkWaveform = new FlxUICheckBox(10, 285, null, null, "Instrumental waveform", 170);
		checkWaveform.callback = function()
		{
			waveformOn = checkWaveform.checked;
			if (waveformOn && !waveform.loadAudio(Paths.inst(loadedAudioSong)))
			{
				waveformOn = false;
				checkWaveform.checked = false;
			}
			waveform.visible = waveformOn;
			if (waveformOn)
				updateGrid();
		};

		tab_group_tools.add(snapLabel);
		tab_group_tools.add(stepperSnap);
		tab_group_tools.add(rateLabel);
		tab_group_tools.add(stepperRate);
		tab_group_tools.add(check_metro);
		tab_group_tools.add(check_hit);
		tab_group_tools.add(undoBtn);
		tab_group_tools.add(redoBtn);
		tab_group_tools.add(mirrorBtn);
		tab_group_tools.add(copyBtn);
		tab_group_tools.add(pasteBtn);
		tab_group_tools.add(startBtn);
		tab_group_tools.add(endBtn);
		tab_group_tools.add(clearSongBtn);
		tab_group_tools.add(saveBtn);
		tab_group_tools.add(checkWaveform);

		UI_box.addGroup(tab_group_tools);
	}

	function showStatus(msg:String):Void
	{
		statusTxt.text = msg;
		statusTxt.alpha = 1;
		statusTimer = 2.5;
	}

	function snapPixels():Float
	{
		return (GRID_SIZE * 16) / snapDiv;
	}

	function setSnap(div:Int):Void
	{
		snapDiv = Std.int(Math.max(4, Math.min(64, div)));
		if (stepperSnap != null && stepperSnap.value != snapDiv)
			stepperSnap.value = snapDiv;
		showStatus("Snap: 1/" + snapDiv);
	}

	function setPlaybackRate(rate:Float):Void
	{
		playbackRate = FlxMath.roundDecimal(Math.max(0.25, Math.min(2, rate)), 2);
		if (FlxG.sound.music != null)
			FlxG.sound.music.pitch = playbackRate;
		if (vocals != null)
			vocals.pitch = playbackRate;
		if (stepperRate != null && stepperRate.value != playbackRate)
			stepperRate.value = playbackRate;
		showStatus("Playback rate: " + playbackRate + "x");
	}

	function snapshotNotes():Array<Array<Dynamic>>
	{
		var snap:Array<Array<Dynamic>> = [];
		for (sec in _song.notes)
		{
			var arr:Array<Dynamic> = [];
			for (n in sec.sectionNotes)
			{
				var nn:Array<Dynamic> = n;
				arr.push(nn.copy());
			}
			snap.push(arr);
		}
		return snap;
	}

	function restoreNotes(snap:Array<Array<Dynamic>>):Void
	{
		for (i in 0...snap.length)
			if (_song.notes[i] != null)
				_song.notes[i].sectionNotes = snap[i];
		curSelectedNote = null;
		selectedNotes = [];
		updateGrid();
		autosaveSong();
	}

	function pushUndo():Void
	{
		undoStack.push(snapshotNotes());
		if (undoStack.length > 100)
			undoStack.shift();
		redoStack = [];
	}

	function undo():Void
	{
		if (undoStack.length == 0)
		{
			showStatus("Nothing to undo");
			return;
		}
		redoStack.push(snapshotNotes());
		restoreNotes(undoStack.pop());
		showStatus("Undo");
	}

	function redo():Void
	{
		if (redoStack.length == 0)
		{
			showStatus("Nothing to redo");
			return;
		}
		undoStack.push(snapshotNotes());
		restoreNotes(redoStack.pop());
		showStatus("Redo");
	}

	function mirrorSection():Void
	{
		pushUndo();
		for (n in _song.notes[curSection].sectionNotes)
		{
			var side:Int = Math.floor(n[1] / 4);
			n[1] = side * 4 + (3 - (n[1] % 4));
		}
		updateGrid();
		autosaveSong();
		showStatus("Mirrored lanes");
	}

	function copyNotes():Void
	{
		noteClipboard = [];
		var start = sectionStartTime();
		var source = selectedNotes.length > 0 ? selectedNotes : _song.notes[curSection].sectionNotes;
		for (n in source)
		{
			var original:Array<Dynamic> = n;
			var copied = original.copy();
			copied[0] -= start;
			noteClipboard.push(copied);
		}
		showStatus("Copied " + noteClipboard.length + " notes");
	}

	function pasteNotes():Void
	{
		if (noteClipboard.length == 0)
		{
			showStatus("Clipboard is empty");
			return;
		}
		pushUndo();
		var start = sectionStartTime();
		for (n in noteClipboard)
		{
			var pasted = n.copy();
			pasted[0] += start;
			_song.notes[curSection].sectionNotes.push(pasted);
		}
		updateGrid();
		autosaveSong();
		showStatus("Pasted " + noteClipboard.length + " notes");
	}

	function deleteSelectedNote():Void
	{
		if (selectedNotes.length == 0)
			return;
		pushUndo();
		for (note in selectedNotes)
			_song.notes[curSection].sectionNotes.remove(note);
		curSelectedNote = null;
		selectedNotes = [];
		updateGrid();
		autosaveSong();
		showStatus("Deleted selected notes");
	}

	function countNotes():Int
	{
		var total:Int = 0;
		for (sec in _song.notes)
			total += sec.sectionNotes.length;
		return total;
	}

	function addSongUI():Void
	{
		var UI_songTitle = new FlxUIInputText(10, 10, 70, _song.song, 8);
		typingShit = UI_songTitle;

		var check_voices = new FlxUICheckBox(10, 25, null, null, "Has voice track", 100);
		check_voices.checked = _song.needsVoices;
		// _song.needsVoices = check_voices.checked;
		check_voices.callback = function()
		{
			_song.needsVoices = check_voices.checked;
			trace('CHECKED!');
		};

		var check_mute_inst = new FlxUICheckBox(10, 200, null, null, "Mute Instrumental (in editor)", 100);
		check_mute_inst.checked = false;
		check_mute_inst.callback = function()
		{
			var vol:Float = 1;

			if (check_mute_inst.checked)
				vol = 0;

			FlxG.sound.music.volume = vol;
		};

		var saveButton:FlxButton = new FlxButton(110, 8, "Save", function()
		{
			saveLevel();
		});

		var reloadSong:FlxButton = new FlxButton(saveButton.x + saveButton.width + 10, saveButton.y, "Reload Audio", function()
		{
			loadSong(_song.song);
		});

		var reloadSongJson:FlxButton = new FlxButton(reloadSong.x, saveButton.y + 30, "Reload JSON", function()
		{
			loadJson(_song.song.toLowerCase());
		});

		
		var restart = new FlxButton(10,140,"Reset", function()
            {
                pushUndo();
                clearSong();
                resetSection(true);
                autosaveSong();
            });

		var loadAutosaveBtn:FlxButton = new FlxButton(reloadSongJson.x, reloadSongJson.y + 30, 'load autosave', loadAutosave);

		var stepperSpeed:FlxUINumericStepper = new FlxUINumericStepper(10, 80, 0.1, 1, 0.1, 10, 1);
		stepperSpeed.value = _song.speed;
		stepperSpeed.name = 'song_speed';

		var stepperBPM:FlxUINumericStepper = new FlxUINumericStepper(10, 65, 0.1, 1, 1.0, 5000.0, 1);
		stepperBPM.value = Conductor.bpm;
		stepperBPM.name = 'song_bpm';

		var characters:Array<String> = CoolUtil.coolTextFile(Paths.txt('characterList'));
		CharacterDefinition.addAvailableCharacters(characters);

		var player1DropDown = new FlxUIDropDownMenu(10, 100, FlxUIDropDownMenu.makeStrIdLabelArray(characters, true), function(character:String)
		{
			_song.player1 = characters[Std.parseInt(character)];
		});
		player1DropDown.selectedLabel = _song.player1;

		var player2DropDown = new FlxUIDropDownMenu(140, 100, FlxUIDropDownMenu.makeStrIdLabelArray(characters, true), function(character:String)
		{
			_song.player2 = characters[Std.parseInt(character)];
		});

		player2DropDown.selectedLabel = _song.player2;

		var tab_group_song = new FlxUI(null, UI_box);
		stageInput = new FlxInputText(10, 245, 270, _song.stage == null ? "" : _song.stage);
		tab_group_song.add(new FlxText(10, 228, 270, "Custom stage name (blank = automatic)", 8));
		tab_group_song.add(stageInput);
		tab_group_song.name = "Song";
		tab_group_song.add(UI_songTitle);
		tab_group_song.add(restart);
		tab_group_song.add(check_voices);
		tab_group_song.add(check_mute_inst);
		tab_group_song.add(saveButton);
		tab_group_song.add(reloadSong);
		tab_group_song.add(reloadSongJson);
		tab_group_song.add(loadAutosaveBtn);
		tab_group_song.add(stepperBPM);
		tab_group_song.add(stepperSpeed);
		tab_group_song.add(player1DropDown);
		tab_group_song.add(player2DropDown);

		UI_box.addGroup(tab_group_song);
		UI_box.scrollFactor.set();

		FlxG.camera.follow(strumLine);
	}

	var stepperLength:FlxUINumericStepper;
	var check_mustHitSection:FlxUICheckBox;
	var check_changeBPM:FlxUICheckBox;
	var stepperSectionBPM:FlxUINumericStepper;
	var check_altAnim:FlxUICheckBox;

	function addSectionUI():Void
	{
		var tab_group_section = new FlxUI(null, UI_box);
		tab_group_section.name = 'Section';

		stepperLength = new FlxUINumericStepper(10, 10, 4, 0, 0, 999, 0);
		stepperLength.value = _song.notes[curSection].lengthInSteps;
		stepperLength.name = "section_length";

		stepperSectionBPM = new FlxUINumericStepper(10, 80, 1, Conductor.bpm, 0, 999, 0);
		stepperSectionBPM.value = Conductor.bpm;
		stepperSectionBPM.name = 'section_bpm';

		var stepperCopy:FlxUINumericStepper = new FlxUINumericStepper(110, 130, 1, 1, -999, 999, 0);

		var copyButton:FlxButton = new FlxButton(10, 130, "Copy last section", function()
		{
			copySection(Std.int(stepperCopy.value));
		});

		var clearSectionButton:FlxButton = new FlxButton(10, 150, "Clear", clearSection);

		var swapSection:FlxButton = new FlxButton(10, 170, "Swap section", function()
		{
			pushUndo();
			for (i in 0..._song.notes[curSection].sectionNotes.length)
			{
				var note = _song.notes[curSection].sectionNotes[i];
				note[1] = (note[1] + 4) % 8;
				_song.notes[curSection].sectionNotes[i] = note;
				updateGrid();
			}
		});

		check_mustHitSection = new FlxUICheckBox(10, 30, null, null, "Must hit section", 100);
		check_mustHitSection.name = 'check_mustHit';
		check_mustHitSection.checked = true;
		// _song.needsVoices = check_mustHit.checked;

		check_altAnim = new FlxUICheckBox(10, 400, null, null, "Alt Animation", 100);
		check_altAnim.name = 'check_altAnim';

		check_changeBPM = new FlxUICheckBox(10, 60, null, null, 'Change BPM', 100);
		check_changeBPM.name = 'check_changeBPM';

		tab_group_section.add(stepperLength);
		tab_group_section.add(stepperSectionBPM);
		tab_group_section.add(stepperCopy);
		tab_group_section.add(check_mustHitSection);
		tab_group_section.add(check_altAnim);
		tab_group_section.add(check_changeBPM);
		tab_group_section.add(copyButton);
		tab_group_section.add(clearSectionButton);
		tab_group_section.add(swapSection);

		UI_box.addGroup(tab_group_section);
	}

	var stepperSusLength:FlxUINumericStepper;

	var tab_group_note:FlxUI;
	
	function addNoteUI():Void
	{
		tab_group_note = new FlxUI(null, UI_box);
		tab_group_note.name = 'Note';

		writingNotesText = new FlxUIText(20,100, 0, "");
		writingNotesText.setFormat("Arial",20,FlxColor.WHITE,FlxTextAlign.LEFT,FlxTextBorderStyle.OUTLINE,FlxColor.BLACK);

		stepperSusLength = new FlxUINumericStepper(10, 10, Conductor.stepCrochet / 2, 0, 0, Conductor.stepCrochet * _song.notes[curSection].lengthInSteps * 4);
		stepperSusLength.value = 0;
		stepperSusLength.name = 'note_susLength';

		var applyLength:FlxButton = new FlxButton(100, 10, 'Apply');
		var typeLabel = new FlxText(10, 55, 270, "Selected note type", 10);
		var normalButton = new FlxButton(10, 75, "Normal", function() setNoteType(""));
		var altButton = new FlxButton(100, 75, "Alt anim", function() setNoteType("alt"));
		var silentButton = new FlxButton(190, 75, "No anim", function() setNoteType("no-animation"));

		tab_group_note.add(writingNotesText);
		tab_group_note.add(stepperSusLength);
		tab_group_note.add(applyLength);
		tab_group_note.add(typeLabel);
		tab_group_note.add(normalButton);
		tab_group_note.add(altButton);
		tab_group_note.add(silentButton);

		UI_box.addGroup(tab_group_note);
	}

	function loadSong(daSong:String):Void
	{
		if (FlxG.sound.music != null)
		{
			FlxG.sound.music.stop();
			// vocals.stop();
		}

		FlxG.sound.playMusic(Paths.inst(daSong), 0.6);
		loadedAudioSong = daSong;
		if (waveformOn)
			waveformOn = waveform.loadAudio(Paths.inst(daSong));

		// WONT WORK FOR TUTORIAL OR TEST SONG!!! REDO LATER
		vocals = new FlxSound().loadEmbedded(Paths.voices(daSong));
		FlxG.sound.list.add(vocals);

		FlxG.sound.music.pause();
		vocals.pause();

		FlxG.sound.music.onComplete = function()
		{
			vocals.pause();
			vocals.time = 0;
			FlxG.sound.music.pause();
			FlxG.sound.music.time = 0;
			changeSection();
		};
	}

	function generateUI():Void
	{
		while (bullshitUI.members.length > 0)
		{
			bullshitUI.remove(bullshitUI.members[0], true);
		}

		// general shit
		var title:FlxText = new FlxText(UI_box.x + 20, UI_box.y + 20, 0);
		bullshitUI.add(title);
		/* 
			var loopCheck = new FlxUICheckBox(UI_box.x + 10, UI_box.y + 50, null, null, "Loops", 100, ['loop check']);
			loopCheck.checked = curNoteSelected.doesLoop;
			tooltips.add(loopCheck, {title: 'Section looping', body: "Whether or not it's a simon says style section", style: tooltipType});
			bullshitUI.add(loopCheck);

		 */
	}

	override function getEvent(id:String, sender:Dynamic, data:Dynamic, ?params:Array<Dynamic>)
	{
		if (id == FlxUICheckBox.CLICK_EVENT)
		{
			var check:FlxUICheckBox = cast sender;
			var label = check.getLabel().text;
			switch (label)
			{
				case 'Must hit section':
					_song.notes[curSection].mustHitSection = check.checked;

					updateHeads();

				case 'Change BPM':
					_song.notes[curSection].changeBPM = check.checked;
					FlxG.log.add('changed bpm shit');
				case "Alt Animation":
					_song.notes[curSection].altAnim = check.checked;
			}
		}
		else if (id == FlxUINumericStepper.CHANGE_EVENT && (sender is FlxUINumericStepper))
		{
			var nums:FlxUINumericStepper = cast sender;
			var wname = nums.name;
			FlxG.log.add(wname);
			if (wname == 'section_length')
			{
				if (nums.value <= 4)
					nums.value = 4;
				_song.notes[curSection].lengthInSteps = Std.int(nums.value);
				updateGrid();
			}
			else if (wname == 'song_speed')
			{
				if (nums.value <= 0)
					nums.value = 0;
				_song.speed = nums.value;
			}
			else if (wname == 'song_bpm')
			{
				if (nums.value <= 0)
					nums.value = 1;
				tempBpm = Std.int(nums.value);
				Conductor.mapBPMChanges(_song);
				Conductor.changeBPM(Std.int(nums.value));
			}
			else if (wname == 'note_susLength')
			{
				if (curSelectedNote == null)
					return;

				if (nums.value <= 0)
					nums.value = 0;
				curSelectedNote[2] = nums.value;
				updateGrid();
			}
			else if (wname == 'tools_snap')
			{
				snapDiv = Std.int(Math.max(4, nums.value));
			}
			else if (wname == 'tools_rate')
			{
				playbackRate = Math.max(0.25, nums.value);
				if (FlxG.sound.music != null)
					FlxG.sound.music.pitch = playbackRate;
				if (vocals != null)
					vocals.pitch = playbackRate;
			}
			else if (wname == 'section_bpm')
			{
				if (nums.value <= 0.1)
					nums.value = 0.1;
				_song.notes[curSection].bpm = Std.int(nums.value);
				updateGrid();
			}
		}

		// FlxG.log.add(id + " WEED " + sender + " WEED " + data + " WEED " + params);
	}

	var updatedSection:Bool = false;

	/* this function got owned LOL
		function lengthBpmBullshit():Float
		{
			if (_song.notes[curSection].changeBPM)
				return _song.notes[curSection].lengthInSteps * (_song.notes[curSection].bpm / _song.bpm);
			else
				return _song.notes[curSection].lengthInSteps;
	}*/
	function sectionStartTime():Float
	{
		var daBPM:Int = _song.bpm;
		var daPos:Float = 0;
		for (i in 0...curSection)
		{
			if (_song.notes[i].changeBPM)
			{
				daBPM = _song.notes[i].bpm;
			}
			daPos += _song.notes[i].lengthInSteps * (1000 * 60 / daBPM) / 4;
		}
		return daPos;
	}

	var writingNotes:Bool = false;

	override function update(elapsed:Float)
	{
		curStep = recalculateSteps();

		var editorTyping = typingShit.hasFocus || stageInput.hasFocus;
		if (FlxG.keys.justPressed.ALT && UI_box.selected_tab == 0 && !editorTyping)
		{
			writingNotes = !writingNotes;
		}

		if (writingNotes)
			writingNotesText.text = "WRITING NOTES";
		else
			writingNotesText.text = "";

		Conductor.songPosition = FlxG.sound.music.time;
		_song.song = typingShit.text;
		_song.stage = stageInput.text.trim();

		var upP = controls.UP_P;
		var rightP = controls.RIGHT_P;
		var downP = controls.DOWN_P;
		var leftP = controls.LEFT_P;

		var controlArray:Array<Bool> = [leftP, downP, upP, rightP];

		if ((upP || rightP || downP || leftP) && writingNotes && !editorTyping)
		{
			pushUndo();
			for(i in 0...controlArray.length)
			{
				if (controlArray[i])
				{
					for (n in 0..._song.notes[curSection].sectionNotes.length)
						{
							var note = _song.notes[curSection].sectionNotes[n];
							if (note == null)
								continue;
							if (note[0] == Conductor.songPosition && note[1] % 4 == i)
							{
								trace('GAMING');
								_song.notes[curSection].sectionNotes.remove(note);
							}
						}
					trace('adding note');
					_song.notes[curSection].sectionNotes.push([Conductor.songPosition, i, 0]);
					updateGrid();
				}
			}

		}

		strumLine.y = getYfromStrum((Conductor.songPosition - sectionStartTime()) % (Conductor.stepCrochet * _song.notes[curSection].lengthInSteps));

		if (FlxG.sound.music.playing
			&& Conductor.songPosition >= sectionStartTime() + Conductor.stepCrochet * _song.notes[curSection].lengthInSteps)
		{
			trace(curStep);
			trace((_song.notes[curSection].lengthInSteps) * (curSection + 1));
			trace('DUMBSHIT');

			if (_song.notes[curSection + 1] == null)
			{
				addSection();
			}

			changeSection(curSection + 1, false);
		}

		FlxG.watch.addQuick('daBeat', curBeat);
		FlxG.watch.addQuick('daStep', curStep);

		if (FlxG.mouse.justPressed || FlxG.mouse.justPressedRight)
		{
			var clickedNote:Note = null;
			for (note in curRenderedNotes.members)
			{
				if (note != null && FlxG.mouse.overlaps(note))
				{
					clickedNote = note;
					break;
				}
			}
			if (clickedNote != null)
			{
				if (FlxG.mouse.justPressedRight)
					deleteNote(clickedNote);
				else
					selectNote(clickedNote);
			}
			else if (FlxG.mouse.justPressed && !FlxG.mouse.justPressedRight)
			{
				if (FlxG.mouse.x > gridBG.x
					&& FlxG.mouse.x < gridBG.x + gridBG.width
					&& FlxG.mouse.y > gridBG.y
					&& FlxG.mouse.y < gridBG.y + (GRID_SIZE * _song.notes[curSection].lengthInSteps))
				{
					FlxG.log.add('added note');
					addNote();
				}
			}
		}

		if (FlxG.mouse.x > gridBG.x
			&& FlxG.mouse.x < gridBG.x + gridBG.width
			&& FlxG.mouse.y > gridBG.y
			&& FlxG.mouse.y < gridBG.y + (GRID_SIZE * _song.notes[curSection].lengthInSteps))
		{
			dummyArrow.visible = true;
			dummyArrow.x = Math.floor(FlxG.mouse.x / GRID_SIZE) * GRID_SIZE;
			if (FlxG.keys.pressed.SHIFT)
				dummyArrow.y = FlxG.mouse.y;
			else
				dummyArrow.y = gridBG.y + Math.floor((FlxG.mouse.y - gridBG.y) / snapPixels()) * snapPixels();
		}
		else
			dummyArrow.visible = false;

		if (FlxG.keys.justPressed.ENTER && !editorTyping)
		{
			lastSection = curSection;

			PlayState.SONG = _song;
			FlxG.sound.music.pitch = 1;
			vocals.pitch = 1;
			FlxG.sound.music.stop();
			vocals.stop();
			FlxG.switchState(new PlayState());
		}

		if (FlxG.keys.justPressed.E && !editorTyping)
		{
			changeNoteSustain(Conductor.stepCrochet);
		}
		if (FlxG.keys.justPressed.Q && !editorTyping)
		{
			changeNoteSustain(-Conductor.stepCrochet);
		}

		if (FlxG.keys.justPressed.TAB && !editorTyping)
		{
			if (FlxG.keys.pressed.SHIFT)
			{
				UI_box.selected_tab -= 1;
				if (UI_box.selected_tab < 0)
					UI_box.selected_tab = 3;
			}
			else
			{
				UI_box.selected_tab += 1;
				if (UI_box.selected_tab >= 4)
					UI_box.selected_tab = 0;
			}
		}

		if (!typingShit.hasFocus && !stageInput.hasFocus)
		{
			if (FlxG.keys.pressed.CONTROL)
			{
				if (FlxG.keys.justPressed.Z)
				{
					if (FlxG.keys.pressed.SHIFT)
						redo();
					else
						undo();
				}
				if (FlxG.keys.justPressed.Y)
					redo();
				if (FlxG.keys.justPressed.C)
					copyNotes();
				if (FlxG.keys.justPressed.V)
					pasteNotes();
				if (FlxG.keys.justPressed.S)
					saveLevel();
			}
			else
			{
				if (FlxG.keys.justPressed.M)
				{
					metronomeOn = !metronomeOn;
					showStatus("Metronome " + (metronomeOn ? "ON" : "OFF"));
				}
				if (FlxG.keys.justPressed.H)
				{
					hitSoundsOn = !hitSoundsOn;
					showStatus("Hit sounds " + (hitSoundsOn ? "ON" : "OFF"));
				}
				if (FlxG.keys.justPressed.LBRACKET)
				{
					var idx = snapPresets.indexOf(snapDiv);
					setSnap(snapPresets[idx <= 0 ? 0 : idx - 1]);
				}
				if (FlxG.keys.justPressed.RBRACKET)
				{
					var idx = snapPresets.indexOf(snapDiv);
					setSnap(snapPresets[(idx < 0 || idx >= snapPresets.length - 1) ? snapPresets.length - 1 : idx + 1]);
				}
				if (FlxG.keys.justPressed.MINUS)
					setPlaybackRate(playbackRate - 0.25);
				if (FlxG.keys.justPressed.PLUS)
					setPlaybackRate(playbackRate + 0.25);
				if (FlxG.keys.justPressed.DELETE)
					deleteSelectedNote();
				if (FlxG.keys.justPressed.HOME)
					resetSection(true);
				if (FlxG.keys.justPressed.END)
					changeSection(_song.notes.length - 1);
			}

			var shiftThing:Int = 1;
			if (FlxG.keys.pressed.SHIFT)
				shiftThing = 4;
			if (!writingNotes)
			{
				if (FlxG.keys.justPressed.RIGHT || FlxG.keys.justPressed.D)
					changeSection(curSection + shiftThing);
				if (FlxG.keys.justPressed.LEFT || FlxG.keys.justPressed.A)
					changeSection(curSection - shiftThing);
			}	
			if (FlxG.keys.justPressed.SPACE)
			{
				if (FlxG.sound.music.playing)
				{
					FlxG.sound.music.pause();
					vocals.pause();
				}
				else
				{
					vocals.play();
					FlxG.sound.music.play();
				}
			}

			if (FlxG.keys.justPressed.R)
			{
				if (FlxG.keys.pressed.SHIFT)
					resetSection(true);
				else
					resetSection();
			}

			if (FlxG.mouse.wheel != 0)
			{
				FlxG.sound.music.pause();
				vocals.pause();

				FlxG.sound.music.time -= (FlxG.mouse.wheel * Conductor.stepCrochet * 0.4);
				vocals.time = FlxG.sound.music.time;
			}

			if (!FlxG.keys.pressed.SHIFT)
			{
				if ((FlxG.keys.pressed.W || FlxG.keys.pressed.S) && !FlxG.keys.pressed.CONTROL)
				{
					FlxG.sound.music.pause();
					vocals.pause();

					var daTime:Float = 700 * FlxG.elapsed;

					if (FlxG.keys.pressed.W)
					{
						FlxG.sound.music.time -= daTime;
					}
					else
						FlxG.sound.music.time += daTime;

					vocals.time = FlxG.sound.music.time;
				}
			}
			else
			{
				if (FlxG.keys.justPressed.W || FlxG.keys.justPressed.S)
				{
					FlxG.sound.music.pause();
					vocals.pause();

					var daTime:Float = Conductor.stepCrochet * 2;

					if (FlxG.keys.justPressed.W)
					{
						FlxG.sound.music.time -= daTime;
					}
					else
						FlxG.sound.music.time += daTime;

					vocals.time = FlxG.sound.music.time;
				}
			}
		}

		_song.bpm = tempBpm;

		if (statusTimer > 0)
		{
			statusTimer -= elapsed;
			if (statusTimer < 0.5)
				statusTxt.alpha = Math.max(0, statusTimer / 0.5);
		}

		if (FlxG.sound.music.playing)
		{
			if (hitSoundsOn)
			{
				for (n in _song.notes[curSection].sectionNotes)
					if (n[0] > lastHitPos && n[0] <= Conductor.songPosition)
						Paths.playHitsound();
			}
			if (metronomeOn && curBeat != lastMetroBeat)
				FlxG.sound.play(Paths.sound('cancelMenu'), 0.4);
		}
		lastHitPos = Conductor.songPosition;
		lastMetroBeat = curBeat;

		var selInfo:String = "none";
		if (curSelectedNote != null)
			selInfo = "lane " + curSelectedNote[1] + " @ " + Std.int(curSelectedNote[0]) + "ms sus " + Std.int(curSelectedNote[2]);

		bpmTxt.text = "KADE CHART EDITOR\n"
			+ Std.string(FlxMath.roundDecimal(Conductor.songPosition / 1000, 2))
			+ " / "
			+ Std.string(FlxMath.roundDecimal(FlxG.sound.music.length / 1000, 2))
			+ "s " + (FlxG.sound.music.playing ? "[PLAYING]" : "[PAUSED]")
			+ "\nSong: " + _song.song
			+ "\nSection: " + curSection + " / " + (_song.notes.length - 1)
			+ "\nBeat: " + curBeat + "  Step: " + curStep
			+ "\nBPM: " + Conductor.bpm + "  Speed: " + _song.speed
			+ "\nSnap: 1/" + snapDiv + "  Rate: " + playbackRate + "x"
			+ "\nNotes: " + _song.notes[curSection].sectionNotes.length + " (total " + countNotes() + ")"
			+ "\nSelected: " + selInfo
			+ "\nMetro: " + (metronomeOn ? "on" : "off") + "  Hit: " + (hitSoundsOn ? "on" : "off")
			+ "\nUndo: " + undoStack.length + "  Redo: " + redoStack.length;
		super.update(elapsed);
	}

	function changeNoteSustain(value:Float):Void
	{
		if (selectedNotes.length > 0)
		{
			pushUndo();
			for (note in selectedNotes)
				note[2] = Math.max(note[2] + value, 0);
			autosaveSong();
		}

		updateNoteUI();
		updateGrid();
	}

	function setNoteType(noteType:String):Void
	{
		if (selectedNotes.length == 0)
		{
			showStatus("Select notes first");
			return;
		}
		pushUndo();
		for (note in selectedNotes)
		{
			if (note.length > 3)
				note[3] = noteType;
			else if (noteType != "")
				note.push(noteType);
		}
		updateGrid();
		autosaveSong();
		showStatus("Set note type: " + (noteType == "" ? "normal" : noteType));
	}

	function recalculateSteps():Int
	{
		var lastChange:BPMChangeEvent = {
			stepTime: 0,
			songTime: 0,
			bpm: 0
		}
		for (i in 0...Conductor.bpmChangeMap.length)
		{
			if (FlxG.sound.music.time > Conductor.bpmChangeMap[i].songTime)
				lastChange = Conductor.bpmChangeMap[i];
		}

		curStep = lastChange.stepTime + Math.floor((FlxG.sound.music.time - lastChange.songTime) / Conductor.stepCrochet);
		updateBeat();

		return curStep;
	}

	function resetSection(songBeginning:Bool = false):Void
	{
		updateGrid();

		FlxG.sound.music.pause();
		vocals.pause();

		// Basically old shit from changeSection???
		FlxG.sound.music.time = sectionStartTime();

		if (songBeginning)
		{
			FlxG.sound.music.time = 0;
			if (curSection != 0)
			{
				curSelectedNote = null;
				selectedNotes = [];
			}
			curSection = 0;
		}

		vocals.time = FlxG.sound.music.time;
		updateCurStep();

		updateGrid();
		updateSectionUI();
	}

	function changeSection(sec:Int = 0, ?updateMusic:Bool = true):Void
	{
		trace('changing section' + sec);

		if (_song.notes[sec] != null)
		{
			trace('naw im not null');
			if (curSection != sec)
			{
				curSelectedNote = null;
				selectedNotes = [];
			}
			curSection = sec;

			updateGrid();

			if (updateMusic)
			{
				FlxG.sound.music.pause();
				vocals.pause();

				/*var daNum:Int = 0;
					var daLength:Float = 0;
					while (daNum <= sec)
					{
						daLength += lengthBpmBullshit();
						daNum++;
				}*/

				FlxG.sound.music.time = sectionStartTime();
				vocals.time = FlxG.sound.music.time;
				updateCurStep();
			}

			updateGrid();
			updateSectionUI();
		}
		else
			trace('bro wtf I AM NULL');
	}

	function copySection(?sectionNum:Int = 1)
	{
		pushUndo();
		var daSec = FlxMath.maxInt(curSection, sectionNum);

		for (note in _song.notes[daSec - sectionNum].sectionNotes)
		{
			var strum = note[0] + Conductor.stepCrochet * (_song.notes[daSec].lengthInSteps * sectionNum);

			var original:Array<Dynamic> = note;
			var copiedNote = original.copy();
			copiedNote[0] = strum;
			_song.notes[daSec].sectionNotes.push(copiedNote);
		}

		updateGrid();
	}

	function updateSectionUI():Void
	{
		var sec = _song.notes[curSection];

		stepperLength.value = sec.lengthInSteps;
		check_mustHitSection.checked = sec.mustHitSection;
		check_altAnim.checked = sec.altAnim;
		check_changeBPM.checked = sec.changeBPM;
		stepperSectionBPM.value = sec.bpm;

		updateHeads();
	}

	function updateHeads():Void
	{
		if (check_mustHitSection.checked)
		{
			leftIcon.animation.play('bf');
			rightIcon.animation.play('dad');
		}
		else
		{
			leftIcon.animation.play('dad');
			rightIcon.animation.play('bf');
		}
	}

	function updateNoteUI():Void
	{
		if (curSelectedNote != null)
			stepperSusLength.value = curSelectedNote[2];
	}

	function updateGrid():Void
	{
		remove(gridBG);
		gridBG.destroy();
		gridBG = FlxGridOverlay.create(GRID_SIZE, GRID_SIZE, GRID_SIZE * 8, GRID_SIZE * _song.notes[curSection].lengthInSteps, true, 0xFF2A2A3C, 0xFF232333);
		insert(0, gridBG);

		remove(gridBlackLine);
		gridBlackLine.destroy();
		gridBlackLine = new FlxSprite(gridBG.x + gridBG.width / 2).makeGraphic(2, Std.int(gridBG.height), FlxColor.BLACK);
		insert(1, gridBlackLine);

		for (line in beatLines.members)
			if (line != null)
				line.destroy();
		beatLines.clear();
		var stepsInSection:Int = _song.notes[curSection].lengthInSteps;
		var s:Int = 0;
		while (s < stepsInSection)
		{
			var isMeasure = (s % 16 == 0);
			var line = new FlxSprite(gridBG.x, gridBG.y + s * GRID_SIZE).makeGraphic(Std.int(gridBG.width), isMeasure ? 3 : 1,
				isMeasure ? 0xFFFFFFFF : 0x66FFFFFF);
			beatLines.add(line);
			s += 4;
		}
		
		while (curRenderedNotes.members.length > 0)
		{
			var note = curRenderedNotes.members[0];
			curRenderedNotes.remove(note, true);
			if (note != null)
				note.destroy();
		}

		while (curRenderedSustains.members.length > 0)
		{
			var sustain = curRenderedSustains.members[0];
			curRenderedSustains.remove(sustain, true);
			if (sustain != null)
				sustain.destroy();
		}

		var sectionInfo:Array<Dynamic> = _song.notes[curSection].sectionNotes;

		if (_song.notes[curSection].changeBPM && _song.notes[curSection].bpm > 0)
		{
			Conductor.changeBPM(_song.notes[curSection].bpm);
			FlxG.log.add('CHANGED BPM!');
		}
		else
		{
			// get last bpm
			var daBPM:Int = _song.bpm;
			for (i in 0...curSection)
				if (_song.notes[i].changeBPM)
					daBPM = _song.notes[i].bpm;
			Conductor.changeBPM(daBPM);
		}

		/* // PORT BULLSHIT, INCASE THERE'S NO SUSTAIN DATA FOR A NOTE
			for (sec in 0..._song.notes.length)
			{
				for (notesse in 0..._song.notes[sec].sectionNotes.length)
				{
					if (_song.notes[sec].sectionNotes[notesse][2] == null)
					{
						trace('SUS NULL');
						_song.notes[sec].sectionNotes[notesse][2] = 0;
					}
				}
			}
		 */

		for (highlight in selectHighlights.members)
			if (highlight != null)
				highlight.destroy();
		selectHighlights.clear();
		if (waveformOn)
		{
			waveform.y = gridBG.y;
			waveform.render(sectionStartTime(), Conductor.stepCrochet * _song.notes[curSection].lengthInSteps,
				Std.int(gridBG.height));
		}

		for (i in sectionInfo)
		{
			var daNoteInfo = i[1];
			var daStrumTime = i[0];
			var daSus = i[2];

			var note:Note = new Note(daStrumTime, daNoteInfo % 4);
			note.sustainLength = daSus;
			note.setGraphicSize(GRID_SIZE, GRID_SIZE);
			note.updateHitbox();
			note.x = Math.floor(daNoteInfo * GRID_SIZE);
			note.y = Math.floor(getYfromStrum((daStrumTime - sectionStartTime()) % (Conductor.stepCrochet * _song.notes[curSection].lengthInSteps)));
			switch (Note.chartNoteType(i))
			{
				case "alt": note.color = 0xFF80FFFF;
				case "no-animation": note.color = 0xFF808080;
				default:
			}

			if (curSelectedNote != null)
			{
				if (curSelectedNote[0] == note.strumTime)
					lastNote = note;
			}
			if (selectedNotes.indexOf(i) != -1)
				selectHighlights.add(new FlxSprite(note.x, note.y).makeGraphic(GRID_SIZE, GRID_SIZE, 0x66FFFF00));

			curRenderedNotes.add(note);

			if (daSus > 0)
			{
				var sustainHeight = daSus / (Conductor.stepCrochet * _song.notes[curSection].lengthInSteps) * gridBG.height;
				var end = new Note(daStrumTime + daSus, daNoteInfo % 4, note, true);
				end.flipY = false;
				end.scale.set(note.scale.x, note.scale.x);
				end.updateHitbox();
				if (end.height > sustainHeight)
				{
					end.scale.y *= sustainHeight / end.height;
					end.updateHitbox();
				}
				var bodyHeight = sustainHeight - end.height;
				if (bodyHeight > 0)
				{
					var body = new Note(daStrumTime, daNoteInfo % 4, note, true);
					body.animation.play(note.animation.curAnim.name.replace("Scroll", "hold"));
					body.flipY = false;
					body.scale.set(note.scale.x, bodyHeight / body.frameHeight);
					body.updateHitbox();
					body.setPosition(note.x + (GRID_SIZE - body.width) / 2, note.y + GRID_SIZE / 2);
					curRenderedSustains.add(body);
				}
				end.setPosition(note.x + (GRID_SIZE - end.width) / 2, note.y + GRID_SIZE / 2 + bodyHeight);
				curRenderedSustains.add(end);
			}
		}
	}

	private function addSection(lengthInSteps:Int = 16):Void
	{
		var sec:SwagSection = {
			lengthInSteps: lengthInSteps,
			bpm: _song.bpm,
			changeBPM: false,
			mustHitSection: true,
			sectionNotes: [],
			typeOfSection: 0,
			altAnim: false
		};

		_song.notes.push(sec);
	}

	function selectNote(note:Note):Void
	{
		var selected:Array<Dynamic> = null;
		for (i in _song.notes[curSection].sectionNotes)
		{
			if (i[0] == note.strumTime && i[1] == Std.int(note.x / GRID_SIZE))
			{
				selected = i;
				break;
			}
		}

		if (selected == null)
			return;
		if (!FlxG.keys.pressed.CONTROL)
			selectedNotes = [selected];
		else if (selectedNotes.indexOf(selected) != -1)
			selectedNotes.remove(selected);
		else
			selectedNotes.push(selected);
		curSelectedNote = selectedNotes.length > 0 ? selectedNotes[selectedNotes.length - 1] : null;
		updateGrid();
		updateNoteUI();
		showStatus("Selected " + selectedNotes.length + " notes");
	}


	function deleteNote(note:Note):Void
		{
			pushUndo();
			lastNote = note;
			var toRemove:Array<Dynamic> = [];
			for (i in _song.notes[curSection].sectionNotes)
			{
				if (i[0] == note.strumTime && i[1] == Std.int(note.x / GRID_SIZE))
					toRemove.push(i);
			}
			for (i in toRemove)
			{
				selectedNotes.remove(i);
				if (curSelectedNote == i)
					curSelectedNote = selectedNotes.length > 0 ? selectedNotes[selectedNotes.length - 1] : null;
				_song.notes[curSection].sectionNotes.remove(i);
			}
	
			updateGrid();
			updateNoteUI();
			autosaveSong();
		}

	function clearSection():Void
	{
		pushUndo();
		_song.notes[curSection].sectionNotes = [];
		curSelectedNote = null;
		selectedNotes = [];

		updateGrid();
		autosaveSong();
	}

	function clearSong():Void
	{
		curSelectedNote = null;
		selectedNotes = [];
		for (daSection in 0..._song.notes.length)
		{
			_song.notes[daSection].sectionNotes = [];
		}

		updateGrid();
	}

	private function addNote(?n:Note):Void
	{
		pushUndo();
		var placementY = FlxG.keys.pressed.SHIFT ? FlxG.mouse.y
			: gridBG.y + Math.floor((FlxG.mouse.y - gridBG.y) / snapPixels()) * snapPixels();
		var noteStrum = getStrumTime(placementY) + sectionStartTime();
		var noteData = Math.floor(FlxG.mouse.x / GRID_SIZE);
		var noteSus = 0;

		if (n != null)
			_song.notes[curSection].sectionNotes.push([n.strumTime, n.noteData, n.sustainLength]);
		else
			_song.notes[curSection].sectionNotes.push([noteStrum, noteData, noteSus]);

		var thingy = _song.notes[curSection].sectionNotes[_song.notes[curSection].sectionNotes.length - 1];

		curSelectedNote = thingy;
		selectedNotes = [thingy];

		updateGrid();
		updateNoteUI();

		autosaveSong();
	}

	function getStrumTime(yPos:Float):Float
	{
		return FlxMath.remapToRange(yPos, gridBG.y, gridBG.y + gridBG.height, 0,
			_song.notes[curSection].lengthInSteps * Conductor.stepCrochet);
	}

	function getYfromStrum(strumTime:Float):Float
	{
		return FlxMath.remapToRange(strumTime, 0, _song.notes[curSection].lengthInSteps * Conductor.stepCrochet,
			gridBG.y, gridBG.y + gridBG.height);
	}

	/*
		function calculateSectionLengths(?sec:SwagSection):Int
		{
			var daLength:Int = 0;

			for (i in _song.notes)
			{
				var swagLength = i.lengthInSteps;

				if (i.typeOfSection == Section.COPYCAT)
					swagLength * 2;

				daLength += swagLength;

				if (sec != null && sec == i)
				{
					trace('swag loop??');
					break;
				}
			}

			return daLength;
	}*/
	private var daSpacing:Float = 0.3;

	function loadLevel():Void
	{
		trace(_song.notes);
	}

	function getNotes():Array<Dynamic>
	{
		var noteData:Array<Dynamic> = [];

		for (i in _song.notes)
		{
			noteData.push(i.sectionNotes);
		}

		return noteData;
	}

	function loadJson(song:String):Void
	{
		var loaded = Song.loadFromJson(song.toLowerCase(), song.toLowerCase());
		if (loaded == null)
			return;
		PlayState.SONG = loaded;
		lastSection = 0;
		FlxG.resetState();
	}

	function loadAutosave():Void
	{
		var loaded = Song.parseJSONshit(FlxG.save.data.autosave);
		if (loaded == null)
			return;
		PlayState.SONG = loaded;
		lastSection = 0;
		FlxG.resetState();
	}

	function autosaveSong():Void
	{
		FlxG.save.data.autosave = Json.stringify({
			"song": _song
		});
		FlxG.save.flush();
	}

	private function saveLevel()
	{
		var json = {
			"song": _song
		};

		var data:String = Json.stringify(json);

		if ((data != null) && (data.length > 0))
		{
			_file = new FileReference();
			_file.addEventListener(Event.COMPLETE, onSaveComplete);
			_file.addEventListener(Event.CANCEL, onSaveCancel);
			_file.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
			_file.save(data.trim(), _song.song.toLowerCase() + ".json");
		}
	}

	function onSaveComplete(_):Void
	{
		_file.removeEventListener(Event.COMPLETE, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
		FlxG.log.notice("Successfully saved LEVEL DATA.");
	}

	/**
	 * Called when the save file dialog is cancelled.
	 */
	function onSaveCancel(_):Void
	{
		_file.removeEventListener(Event.COMPLETE, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}

	/**
	 * Called if there is an error while saving the gameplay recording.
	 */
	function onSaveError(_):Void
	{
		_file.removeEventListener(Event.COMPLETE, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
		FlxG.log.error("Problem saving Level data");
	}
}
