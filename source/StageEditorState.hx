package;

import EditorData.StageData;
import EditorData.StageSpriteData;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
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

using StringTools;

/**
 * Full Stage Editor for Kade Engine 1.7.
 * Visually edit stage sprites, layers, parallax scroll, character positions,
 * camera offsets, and default zoom, then export as Stage JSON or Haxe snippet.
 */
class StageEditorState extends MusicBeatState
{
	var _saveFile:FileReference;
	var _loadFile:FileReference;

	var daStage:String = 'stage';
	var daGf:String = 'gf';
	var daBf:String = 'bf';
	var daDad:String = 'dad';
	var fromEditors:Bool = true;

	var stageData:StageData;
	var stages:Array<String> = [];
	var characters:Array<String> = [];

	var camGame:FlxCamera;
	var camHUD:FlxCamera;
	var camFollow:FlxObject;

	// Layer groups matching PlayState draw order
	var layerBG:FlxTypedGroup<FlxSprite>;
	var layerFrontGF:FlxTypedGroup<FlxSprite>;
	var layerFrontDad:FlxTypedGroup<FlxSprite>;
	var layerFrontBF:FlxTypedGroup<FlxSprite>;
	var spriteMap:Map<Int, FlxSprite> = new Map<Int, FlxSprite>();

	var gf:Character;
	var dad:Character;
	var boyfriend:Boyfriend;

	// Camera focus markers & 16:9 viewport frame
	var camMarkerBF:FlxSprite;
	var camMarkerDad:FlxSprite;
	var camMarkerGF:FlxSprite;
	var frameTop:FlxSprite;
	var frameBottom:FlxSprite;
	var frameLeft:FlxSprite;
	var frameRight:FlxSprite;
	var showCamMarkers:Bool = true;
	var showFrame:Bool = true;

	// Editing mode/selection
	// targetType: "bf", "gf", "dad", "camBF", "camDad", "camGF", "sprite"
	var targetType:String = "bf";
	var curSpriteIndex:Int = 0;

	// Drag / Pan state
	var dragging:Bool = false;
	var dragStartMouse:FlxPoint = new FlxPoint();
	var dragStartObjPos:FlxPoint = new FlxPoint();
	var panning:Bool = false;
	var panStartMouse:FlxPoint = new FlxPoint();
	var panStartCam:FlxPoint = new FlxPoint();

	// HUD
	var infoText:FlxText;
	var statusText:FlxText;
	var helpText:FlxText;
	var showHelp:Bool = true;
	var statusTimer:Float = 0;

	// UI
	var UI_box:FlxUITabMenu;
	var inputTexts:Array<FlxUIInputText> = [];

	// Stage tab
	var stageDropDown:FlxUIDropDownMenu;
	var stageNameInput:FlxUIInputText;
	var zoomStepper:FlxUINumericStepper;
	var pixelCheck:FlxUICheckBox;
	var hideGfCheck:FlxUICheckBox;
	var bfDropDown:FlxUIDropDownMenu;
	var gfDropDown:FlxUIDropDownMenu;
	var dadDropDown:FlxUIDropDownMenu;

	// Positions tab
	var targetDropDown:FlxUIDropDownMenu;
	var posXStepper:FlxUINumericStepper;
	var posYStepper:FlxUINumericStepper;
	var camMarkersCheck:FlxUICheckBox;
	var frameCheck:FlxUICheckBox;

	// Sprites tab
	var spriteDropDown:FlxUIDropDownMenu;
	var sprNameInput:FlxUIInputText;
	var sprImageInput:FlxUIInputText;
	var sprLibInput:FlxUIInputText;
	var sprLayerDropDown:FlxUIDropDownMenu;
	var sprXStepper:FlxUINumericStepper;
	var sprYStepper:FlxUINumericStepper;
	var sprScrollXStepper:FlxUINumericStepper;
	var sprScrollYStepper:FlxUINumericStepper;
	var sprScaleXStepper:FlxUINumericStepper;
	var sprScaleYStepper:FlxUINumericStepper;
	var sprAlphaStepper:FlxUINumericStepper;
	var sprAACheck:FlxUICheckBox;
	var sprFlipXCheck:FlxUICheckBox;
	var sprFlipYCheck:FlxUICheckBox;
	var sprAnimCheck:FlxUICheckBox;
	var sprAnimNameInput:FlxUIInputText;
	var sprAnimPrefixInput:FlxUIInputText;
	var sprAnimFpsStepper:FlxUINumericStepper;
	var sprAnimLoopCheck:FlxUICheckBox;

	public function new(daStage:String = 'stage', daGf:String = 'gf', daBf:String = 'bf', daDad:String = 'dad', ?fromEditors:Bool = true)
	{
		super();
		this.daStage = daStage != null && daStage.length > 0 ? daStage : 'stage';
		this.daGf = daGf != null && daGf.length > 0 ? daGf : 'gf';
		this.daBf = daBf != null && daBf.length > 0 ? daBf : 'bf';
		this.daDad = daDad != null && daDad.length > 0 ? daDad : 'dad';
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

		stages = EditorData.getStageList();
		if (stages.length == 0)
			stages = ['stage', 'halloween', 'philly', 'limo', 'mall', 'mallEvil', 'school', 'schoolEvil'];
		characters = EditorData.getCharacterList();
		if (characters.length == 0)
			characters = ['bf', 'dad', 'gf'];

		// Create layer groups
		layerBG = new FlxTypedGroup<FlxSprite>();
		layerFrontGF = new FlxTypedGroup<FlxSprite>();
		layerFrontDad = new FlxTypedGroup<FlxSprite>();
		layerFrontBF = new FlxTypedGroup<FlxSprite>();

		add(layerBG);

		gf = new Character(400, 130, daGf);
		gf.debugMode = true;
		gf.scrollFactor.set(0.95, 0.95);
		add(gf);
		add(layerFrontGF);

		dad = new Character(100, 100, daDad);
		dad.debugMode = true;
		add(dad);
		add(layerFrontDad);

		boyfriend = new Boyfriend(770, 450, daBf);
		boyfriend.debugMode = true;
		add(boyfriend);
		add(layerFrontBF);

		// Camera markers
		camMarkerBF = new FlxSprite().makeGraphic(20, 20, FlxColor.CYAN);
		camMarkerDad = new FlxSprite().makeGraphic(20, 20, FlxColor.MAGENTA);
		camMarkerGF = new FlxSprite().makeGraphic(20, 20, FlxColor.YELLOW);
		add(camMarkerBF);
		add(camMarkerDad);
		add(camMarkerGF);

		// 16:9 viewport frame showing what fits at stage's defaultZoom
		frameTop = new FlxSprite().makeGraphic(1, 3, 0xAA00FFFF);
		frameBottom = new FlxSprite().makeGraphic(1, 3, 0xAA00FFFF);
		frameLeft = new FlxSprite().makeGraphic(3, 1, 0xAA00FFFF);
		frameRight = new FlxSprite().makeGraphic(3, 1, 0xAA00FFFF);
		frameTop.scrollFactor.set();
		frameBottom.scrollFactor.set();
		frameLeft.scrollFactor.set();
		frameRight.scrollFactor.set();
		frameTop.cameras = [camHUD];
		frameBottom.cameras = [camHUD];
		frameLeft.cameras = [camHUD];
		frameRight.cameras = [camHUD];
		add(frameTop);
		add(frameBottom);
		add(frameLeft);
		add(frameRight);

		camFollow = new FlxObject(640, 360, 2, 2);
		add(camFollow);
		camGame.follow(camFollow);

		// HUD texts
		infoText = new FlxText(12, 12, 0, "", 16);
		infoText.setFormat("VCR OSD Mono", 16, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		infoText.scrollFactor.set();
		infoText.cameras = [camHUD];
		add(infoText);

		statusText = new FlxText(12, 54, 0, "", 16);
		statusText.setFormat("VCR OSD Mono", 16, FlxColor.LIME, LEFT, OUTLINE, FlxColor.BLACK);
		statusText.scrollFactor.set();
		statusText.cameras = [camHUD];
		add(statusText);

		stageData = EditorData.getDefaultStageData(daStage);

		// UI Box
		var tabs = [
			{name: "Stage", label: "Stage"},
			{name: "Positions", label: "Positions"},
			{name: "Sprites", label: "Sprites"}
		];
		UI_box = new FlxUITabMenu(null, tabs, true);
		UI_box.scrollFactor.set();
		UI_box.resize(310, 545);
		UI_box.x = FlxG.width - UI_box.width - 12;
		UI_box.y = 12;
		add(UI_box);

		addStageTab();
		addPositionsTab();
		addSpritesTab();
		UI_box.cameras = [camHUD];

		addHelpText();

		rebuildStageSprites();
		applyStageCharacterPositions();
		camGame.zoom = stageData.defaultZoom;
		syncAllUI();
		updateCamMarkers();
		updateViewportFrame();

		super.create();
	}

	function resetToDefaultStage():Void
	{
		stageData = EditorData.getDefaultStageData(daStage);
		curSpriteIndex = 0;
		rebuildStageSprites();
		applyStageCharacterPositions();
		camGame.zoom = stageData.defaultZoom;
		syncAllUI();
		updateCamMarkers();
		updateViewportFrame();
		setStatus("Loaded stage: " + daStage);
	}

	function addStageTab():Void
	{
		var tab = new FlxUI(null, UI_box);
		tab.name = "Stage";

		var presetLabel = new FlxText(10, 6, 0, "Load Stage Preset:");
		var nameLabel = new FlxText(10, 54, 0, "Stage ID / Name:");
		stageNameInput = new FlxUIInputText(10, 70, 280, stageData.name, 10);
		inputTexts.push(stageNameInput);

		var zoomLabel = new FlxText(10, 100, 0, "Default Zoom:");
		zoomStepper = new FlxUINumericStepper(10, 116, 0.05, stageData.defaultZoom, 0.2, 2.5, 2);
		zoomStepper.name = 'stage_zoom';

		var applyZoomBtn = new FlxButton(115, 114, "Apply Zoom", function()
		{
			camGame.zoom = stageData.defaultZoom;
		});

		pixelCheck = new FlxUICheckBox(10, 146, null, null, "Pixel Stage", 120);
		pixelCheck.checked = stageData.isPixelStage;
		pixelCheck.callback = function()
		{
			stageData.isPixelStage = pixelCheck.checked;
		};

		hideGfCheck = new FlxUICheckBox(150, 146, null, null, "Hide GF", 120);
		hideGfCheck.checked = stageData.hideGirlfriend;
		hideGfCheck.callback = function()
		{
			stageData.hideGirlfriend = hideGfCheck.checked;
			gf.visible = !stageData.hideGirlfriend;
		};

		var bfLabel = new FlxText(10, 180, 0, "Preview Boyfriend:");
		var gfLabel = new FlxText(10, 228, 0, "Preview Girlfriend:");
		var dadLabel = new FlxText(10, 276, 0, "Preview Opponent:");

		var saveBtn = new FlxButton(10, 340, "Save JSON", function()
		{
			saveStageJson();
		});
		var loadBtn = new FlxButton(105, 340, "Load JSON", function()
		{
			loadStageJsonDialog();
		});
		var exportBtn = new FlxButton(200, 340, "Export .hx", function()
		{
			exportHaxeSnippet();
		});

		var resetStageBtn = new FlxButton(10, 376, "Reset Stage", function()
		{
			resetToDefaultStage();
		});

		var backBtn = new FlxButton(105, 376, "Exit (ESC)", function()
		{
			exitState();
		});

		var noteText = new FlxText(10, 412, 280,
			"Tips:\n- Drag BF / GF / Dad / Sprites directly!\n- Select camBF / camDad / camGF in Positions tab to adjust camera focus points.\n- 'Export .hx' saves a ready-to-paste Stage.hx & PlayState.hx snippet.\n- Saved JSON goes in assets/preload/data/stages/<name>.json",
			11);
		noteText.color = 0xFFDDDDDD;

		// Add dropdowns bottom-to-top so popups render cleanly
		dadDropDown = new FlxUIDropDownMenu(10, 292, FlxUIDropDownMenu.makeStrIdLabelArray(characters, true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < characters.length)
			{
				daDad = characters[idx];
				reloadPreviewCharacters();
			}
		});
		dadDropDown.selectedLabel = daDad;

		gfDropDown = new FlxUIDropDownMenu(10, 244, FlxUIDropDownMenu.makeStrIdLabelArray(characters, true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < characters.length)
			{
				daGf = characters[idx];
				reloadPreviewCharacters();
			}
		});
		gfDropDown.selectedLabel = daGf;

		bfDropDown = new FlxUIDropDownMenu(10, 196, FlxUIDropDownMenu.makeStrIdLabelArray(characters, true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < characters.length)
			{
				daBf = characters[idx];
				reloadPreviewCharacters();
			}
		});
		bfDropDown.selectedLabel = daBf;

		stageDropDown = new FlxUIDropDownMenu(10, 22, FlxUIDropDownMenu.makeStrIdLabelArray(stages, true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < stages.length)
			{
				daStage = stages[idx];
				stageData = EditorData.getDefaultStageData(daStage);
				curSpriteIndex = 0;
				rebuildStageSprites();
				applyStageCharacterPositions();
				camGame.zoom = stageData.defaultZoom;
				syncAllUI();
				updateCamMarkers();
				setStatus("Loaded stage: " + daStage);
			}
		});
		stageDropDown.selectedLabel = daStage;

		tab.add(presetLabel);
		tab.add(nameLabel);
		tab.add(stageNameInput);
		tab.add(zoomLabel);
		tab.add(zoomStepper);
		tab.add(applyZoomBtn);
		tab.add(pixelCheck);
		tab.add(hideGfCheck);
		tab.add(bfLabel);
		tab.add(gfLabel);
		tab.add(dadLabel);
		tab.add(saveBtn);
		tab.add(loadBtn);
		tab.add(exportBtn);
		tab.add(resetStageBtn);
		tab.add(backBtn);
		tab.add(noteText);
		tab.add(dadDropDown);
		tab.add(gfDropDown);
		tab.add(bfDropDown);
		tab.add(stageDropDown);

		UI_box.addGroup(tab);
	}

	function addPositionsTab():Void
	{
		var tab = new FlxUI(null, UI_box);
		tab.name = "Positions";

		var tLabel = new FlxText(10, 6, 0, "Selected Target:");

		var xLabel = new FlxText(10, 56, 0, "X Position / Offset:");
		posXStepper = new FlxUINumericStepper(10, 72, 10, 0, -4000, 4000, 0);
		posXStepper.name = 'target_x';

		var yLabel = new FlxText(155, 56, 0, "Y Position / Offset:");
		posYStepper = new FlxUINumericStepper(155, 72, 10, 0, -4000, 4000, 0);
		posYStepper.name = 'target_y';

		var selBFBtn = new FlxButton(10, 110, "Select BF (1)", function() selectTarget("bf"));
		var selGFBtn = new FlxButton(105, 110, "Select GF (2)", function() selectTarget("gf"));
		var selDadBtn = new FlxButton(200, 110, "Select Dad (3)", function() selectTarget("dad"));

		var selCamBFBtn = new FlxButton(10, 142, "Cam BF", function() selectTarget("camBF"));
		var selCamGFBtn = new FlxButton(105, 142, "Cam GF", function() selectTarget("camGF"));
		var selCamDadBtn = new FlxButton(200, 142, "Cam Dad", function() selectTarget("camDad"));

		var focLabel = new FlxText(10, 182, 0, "Snap Camera Preview:");
		var focBFBtn = new FlxButton(10, 200, "Focus BF", function() focusCameraOn("bf"));
		var focGFBtn = new FlxButton(105, 200, "Focus GF", function() focusCameraOn("gf"));
		var focDadBtn = new FlxButton(200, 200, "Focus Dad", function() focusCameraOn("dad"));

		var resetPosBtn = new FlxButton(10, 236, "Reset Chars", function()
		{
			stageData.boyfriend = [770, 450];
			stageData.girlfriend = [400, 130];
			stageData.opponent = [100, 100];
			applyStageCharacterPositions();
			syncPositionSteppers();
			updateCamMarkers();
			setStatus("Reset character positions");
		});

		camMarkersCheck = new FlxUICheckBox(10, 276, null, null, "Show Cam Markers (Cyan=BF, Mag=Dad, Yel=GF)", 260);
		camMarkersCheck.checked = showCamMarkers;
		camMarkersCheck.callback = function()
		{
			showCamMarkers = camMarkersCheck.checked;
			updateCamMarkers();
		};

		frameCheck = new FlxUICheckBox(10, 310, null, null, "Show 1280x720 Viewport Frame", 240);
		frameCheck.checked = showFrame;
		frameCheck.callback = function()
		{
			showFrame = frameCheck.checked;
			updateViewportFrame();
		};

		targetDropDown = new FlxUIDropDownMenu(10, 22,
			FlxUIDropDownMenu.makeStrIdLabelArray(["bf", "gf", "dad", "camBF", "camGF", "camDad", "sprite"], true), function(val:String)
		{
			var opts = ["bf", "gf", "dad", "camBF", "camGF", "camDad", "sprite"];
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < opts.length)
				selectTarget(opts[idx]);
		});
		targetDropDown.selectedLabel = targetType;

		tab.add(tLabel);
		tab.add(xLabel);
		tab.add(posXStepper);
		tab.add(yLabel);
		tab.add(posYStepper);
		tab.add(selBFBtn);
		tab.add(selGFBtn);
		tab.add(selDadBtn);
		tab.add(selCamBFBtn);
		tab.add(selCamGFBtn);
		tab.add(selCamDadBtn);
		tab.add(focLabel);
		tab.add(focBFBtn);
		tab.add(focGFBtn);
		tab.add(focDadBtn);
		tab.add(resetPosBtn);
		tab.add(camMarkersCheck);
		tab.add(frameCheck);
		tab.add(targetDropDown);

		UI_box.addGroup(tab);
	}

	function addSpritesTab():Void
	{
		var tab = new FlxUI(null, UI_box);
		tab.name = "Sprites";

		var sprLabel = new FlxText(10, 6, 0, "Select Sprite:");

		var addBtn = new FlxButton(10, 50, "Add", function() addNewSprite());
		var dupBtn = new FlxButton(105, 50, "Duplicate", function() duplicateSprite());
		var remBtn = new FlxButton(200, 50, "Remove", function() removeSprite());

		var nameLabel = new FlxText(10, 78, 0, "Name:");
		sprNameInput = new FlxUIInputText(10, 94, 130, "", 9);
		inputTexts.push(sprNameInput);

		var libLabel = new FlxText(150, 78, 0, "Library (shared/weekN):");
		sprLibInput = new FlxUIInputText(150, 94, 140, "shared", 9);
		inputTexts.push(sprLibInput);

		var imgLabel = new FlxText(10, 118, 0, "Image Path (inside images/):");
		sprImageInput = new FlxUIInputText(10, 134, 200, "", 9);
		inputTexts.push(sprImageInput);
		var reloadSprBtn = new FlxButton(216, 132, "Reload", function()
		{
			syncSpriteInputsToData();
			rebuildStageSprites();
			setStatus("Reloaded stage sprites");
		});

		var layLabel = new FlxText(10, 160, 0, "Layer:");
		var upBtn = new FlxButton(155, 174, "Move Up", function() moveSpriteOrder(-1));
		var downBtn = new FlxButton(230, 174, "Down", function() moveSpriteOrder(1));

		var xLabel = new FlxText(10, 206, 0, "X:");
		sprXStepper = new FlxUINumericStepper(10, 222, 10, 0, -4000, 4000, 0);
		sprXStepper.name = 'spr_x';
		var yLabel = new FlxText(105, 206, 0, "Y:");
		sprYStepper = new FlxUINumericStepper(105, 222, 10, 0, -4000, 4000, 0);
		sprYStepper.name = 'spr_y';
		var alphaLabel = new FlxText(200, 206, 0, "Alpha:");
		sprAlphaStepper = new FlxUINumericStepper(200, 222, 0.05, 1, 0, 1, 2);
		sprAlphaStepper.name = 'spr_alpha';

		var sxLabel = new FlxText(10, 250, 0, "Scroll X:");
		sprScrollXStepper = new FlxUINumericStepper(10, 266, 0.05, 1, 0, 3, 2);
		sprScrollXStepper.name = 'spr_scrollx';
		var syLabel = new FlxText(155, 250, 0, "Scroll Y:");
		sprScrollYStepper = new FlxUINumericStepper(155, 266, 0.05, 1, 0, 3, 2);
		sprScrollYStepper.name = 'spr_scrolly';

		var scxLabel = new FlxText(10, 294, 0, "Scale X:");
		sprScaleXStepper = new FlxUINumericStepper(10, 310, 0.05, 1, 0.05, 15, 2);
		sprScaleXStepper.name = 'spr_scalex';
		var scyLabel = new FlxText(155, 294, 0, "Scale Y:");
		sprScaleYStepper = new FlxUINumericStepper(155, 310, 0.05, 1, 0.05, 15, 2);
		sprScaleYStepper.name = 'spr_scaley';

		sprAACheck = new FlxUICheckBox(10, 340, null, null, "Antialias", 90);
		sprAACheck.callback = function()
		{
			var s = getSelectedSpriteData();
			if (s != null)
			{
				s.antialiasing = sprAACheck.checked;
				applySpriteProps(curSpriteIndex);
			}
		};
		sprFlipXCheck = new FlxUICheckBox(105, 340, null, null, "Flip X", 80);
		sprFlipXCheck.callback = function()
		{
			var s = getSelectedSpriteData();
			if (s != null)
			{
				s.flipX = sprFlipXCheck.checked;
				applySpriteProps(curSpriteIndex);
			}
		};
		sprFlipYCheck = new FlxUICheckBox(195, 340, null, null, "Flip Y", 80);
		sprFlipYCheck.callback = function()
		{
			var s = getSelectedSpriteData();
			if (s != null)
			{
				s.flipY = sprFlipYCheck.checked;
				applySpriteProps(curSpriteIndex);
			}
		};

		sprAnimCheck = new FlxUICheckBox(10, 370, null, null, "Animated (Sparrow/Packer)", 180);
		sprAnimCheck.callback = function()
		{
			var s = getSelectedSpriteData();
			if (s != null)
			{
				s.animated = sprAnimCheck.checked;
				rebuildStageSprites();
			}
		};

		var aNameLabel = new FlxText(10, 396, 0, "Anim Name:");
		sprAnimNameInput = new FlxUIInputText(10, 412, 110, "idle", 9);
		inputTexts.push(sprAnimNameInput);

		var aFpsLabel = new FlxText(130, 396, 0, "FPS:");
		sprAnimFpsStepper = new FlxUINumericStepper(130, 412, 1, 24, 1, 60, 0);
		sprAnimFpsStepper.name = 'spr_fps';

		sprAnimLoopCheck = new FlxUICheckBox(215, 412, null, null, "Loop", 70);
		sprAnimLoopCheck.checked = true;
		sprAnimLoopCheck.callback = function()
		{
			var s = getSelectedSpriteData();
			if (s != null)
				s.animLoop = sprAnimLoopCheck.checked;
		};

		var aPrefLabel = new FlxText(10, 438, 0, "XML Prefix:");
		sprAnimPrefixInput = new FlxUIInputText(10, 454, 280, "", 9);
		inputTexts.push(sprAnimPrefixInput);

		var applyAnimBtn = new FlxButton(10, 480, "Apply Anim", function()
		{
			syncSpriteInputsToData();
			rebuildStageSprites();
		});
		var editSprBtn = new FlxButton(115, 480, "Drag This Sprite", function()
		{
			selectTarget("sprite");
		});

		// Add dropdowns last
		sprLayerDropDown = new FlxUIDropDownMenu(10, 176, FlxUIDropDownMenu.makeStrIdLabelArray(["bg", "frontGF", "frontDad", "frontBF"], true),
			function(val:String)
			{
				var layers = ["bg", "frontGF", "frontDad", "frontBF"];
				var idx = Std.parseInt(val);
				var s = getSelectedSpriteData();
				if (s != null && idx != null && idx >= 0 && idx < layers.length)
				{
					s.layer = layers[idx];
					rebuildStageSprites();
				}
			});

		spriteDropDown = new FlxUIDropDownMenu(10, 22, FlxUIDropDownMenu.makeStrIdLabelArray([""], true), function(val:String)
		{
			var idx = Std.parseInt(val);
			if (idx != null && idx >= 0 && idx < stageData.sprites.length)
			{
				curSpriteIndex = idx;
				selectTarget("sprite");
				syncSpriteFields();
			}
		});

		tab.add(sprLabel);
		tab.add(addBtn);
		tab.add(dupBtn);
		tab.add(remBtn);
		tab.add(nameLabel);
		tab.add(sprNameInput);
		tab.add(libLabel);
		tab.add(sprLibInput);
		tab.add(imgLabel);
		tab.add(sprImageInput);
		tab.add(reloadSprBtn);
		tab.add(layLabel);
		tab.add(upBtn);
		tab.add(downBtn);
		tab.add(xLabel);
		tab.add(sprXStepper);
		tab.add(yLabel);
		tab.add(sprYStepper);
		tab.add(alphaLabel);
		tab.add(sprAlphaStepper);
		tab.add(sxLabel);
		tab.add(sprScrollXStepper);
		tab.add(syLabel);
		tab.add(sprScrollYStepper);
		tab.add(scxLabel);
		tab.add(sprScaleXStepper);
		tab.add(scyLabel);
		tab.add(sprScaleYStepper);
		tab.add(sprAACheck);
		tab.add(sprFlipXCheck);
		tab.add(sprFlipYCheck);
		tab.add(sprAnimCheck);
		tab.add(aNameLabel);
		tab.add(sprAnimNameInput);
		tab.add(aFpsLabel);
		tab.add(sprAnimFpsStepper);
		tab.add(sprAnimLoopCheck);
		tab.add(aPrefLabel);
		tab.add(sprAnimPrefixInput);
		tab.add(applyAnimBtn);
		tab.add(editSprBtn);
		tab.add(sprLayerDropDown);
		tab.add(spriteDropDown);

		UI_box.addGroup(tab);
	}

	function clearLayer(grp:FlxTypedGroup<FlxSprite>):Void
	{
		while (grp.members.length > 0)
		{
			var spr = grp.members[0];
			spr.destroy();
			grp.remove(spr, true);
		}
	}

	function rebuildStageSprites():Void
	{
		clearLayer(layerBG);
		clearLayer(layerFrontGF);
		clearLayer(layerFrontDad);
		clearLayer(layerFrontBF);
		spriteMap = new Map<Int, FlxSprite>();

		for (i in 0...stageData.sprites.length)
		{
			var sd = stageData.sprites[i];
			var spr = new FlxSprite(sd.x, sd.y);

			var loadedOk = false;
			if (sd.animated && sd.animPrefix != null && sd.animPrefix.trim().length > 0)
			{
				var frames = EditorData.loadStageFrames(sd.image, sd.library);
				if (frames != null)
				{
					spr.frames = frames;
					var aName = sd.animName != null && sd.animName.trim().length > 0 ? sd.animName.trim() : 'idle';
					spr.animation.addByPrefix(aName, sd.animPrefix.trim(), sd.animFps > 0 ? sd.animFps : 24, sd.animLoop);
					spr.animation.play(aName);
					loadedOk = true;
				}
			}
			else
			{
				var graph = EditorData.loadStageGraphic(sd.image, sd.library);
				if (graph != null)
				{
					spr.loadGraphic(graph);
					loadedOk = true;
				}
			}

			if (!loadedOk)
				spr.makeGraphic(200, 140, 0x99FF00FF);

			spr.scrollFactor.set(sd.scrollX, sd.scrollY);
			spr.scale.set(sd.scaleX, sd.scaleY);
			spr.updateHitbox();
			spr.alpha = sd.alpha;
			spr.flipX = sd.flipX;
			spr.flipY = sd.flipY;
			spr.antialiasing = sd.antialiasing && FlxG.save.data.antialiasing;

			spriteMap.set(i, spr);
			switch (sd.layer)
			{
				case 'frontGF':
					layerFrontGF.add(spr);
				case 'frontDad':
					layerFrontDad.add(spr);
				case 'frontBF':
					layerFrontBF.add(spr);
				default:
					layerBG.add(spr);
			}
		}

		refreshSpriteDropdown();
	}

	function applySpriteProps(index:Int):Void
	{
		if (index < 0 || index >= stageData.sprites.length)
			return;
		var sd = stageData.sprites[index];
		var spr = spriteMap.get(index);
		if (spr == null)
			return;
		spr.setPosition(sd.x, sd.y);
		spr.scrollFactor.set(sd.scrollX, sd.scrollY);
		spr.scale.set(sd.scaleX, sd.scaleY);
		spr.updateHitbox();
		spr.alpha = sd.alpha;
		spr.flipX = sd.flipX;
		spr.flipY = sd.flipY;
		spr.antialiasing = sd.antialiasing && FlxG.save.data.antialiasing;
	}

	function reloadPreviewCharacters():Void
	{
		var oldGf = gf;
		var oldDad = dad;
		var oldBf = boyfriend;

		gf = new Character(stageData.girlfriend[0], stageData.girlfriend[1], daGf);
		gf.debugMode = true;
		gf.scrollFactor.set(0.95, 0.95);
		gf.visible = !stageData.hideGirlfriend;
		replace(oldGf, gf);
		oldGf.destroy();

		dad = new Character(stageData.opponent[0], stageData.opponent[1], daDad);
		dad.debugMode = true;
		replace(oldDad, dad);
		oldDad.destroy();

		boyfriend = new Boyfriend(stageData.boyfriend[0], stageData.boyfriend[1], daBf);
		boyfriend.debugMode = true;
		replace(oldBf, boyfriend);
		oldBf.destroy();

		updateCamMarkers();
	}

	function applyStageCharacterPositions():Void
	{
		boyfriend.setPosition(stageData.boyfriend[0], stageData.boyfriend[1]);
		gf.setPosition(stageData.girlfriend[0], stageData.girlfriend[1]);
		gf.visible = !stageData.hideGirlfriend;
		dad.setPosition(stageData.opponent[0], stageData.opponent[1]);
		updateCamMarkers();
	}

	function getSelectedSpriteData():StageSpriteData
	{
		if (stageData.sprites.length == 0)
			return null;
		if (curSpriteIndex < 0)
			curSpriteIndex = 0;
		if (curSpriteIndex >= stageData.sprites.length)
			curSpriteIndex = stageData.sprites.length - 1;
		return stageData.sprites[curSpriteIndex];
	}

	function addNewSprite():Void
	{
		var newSpr:StageSpriteData = {
			name: "sprite_" + (stageData.sprites.length + 1),
			image: "stageback",
			library: "shared",
			x: 0,
			y: 0,
			scrollX: 1,
			scrollY: 1,
			scaleX: 1,
			scaleY: 1,
			alpha: 1,
			antialiasing: true,
			flipX: false,
			flipY: false,
			layer: "bg",
			animated: false,
			animName: "idle",
			animPrefix: "",
			animFps: 24,
			animLoop: true
		};
		stageData.sprites.push(newSpr);
		curSpriteIndex = stageData.sprites.length - 1;
		targetType = "sprite";
		rebuildStageSprites();
		syncSpriteFields();
		syncPositionSteppers();
		setStatus("Added sprite: " + newSpr.name);
	}

	function duplicateSprite():Void
	{
		var cur = getSelectedSpriteData();
		if (cur == null)
			return;
		var copy:StageSpriteData = {
			name: cur.name + "_copy",
			image: cur.image,
			library: cur.library,
			x: cur.x + 25,
			y: cur.y + 25,
			scrollX: cur.scrollX,
			scrollY: cur.scrollY,
			scaleX: cur.scaleX,
			scaleY: cur.scaleY,
			alpha: cur.alpha,
			antialiasing: cur.antialiasing,
			flipX: cur.flipX,
			flipY: cur.flipY,
			layer: cur.layer,
			animated: cur.animated,
			animName: cur.animName,
			animPrefix: cur.animPrefix,
			animFps: cur.animFps,
			animLoop: cur.animLoop
		};
		stageData.sprites.push(copy);
		curSpriteIndex = stageData.sprites.length - 1;
		targetType = "sprite";
		rebuildStageSprites();
		syncSpriteFields();
		setStatus("Duplicated: " + copy.name);
	}

	function removeSprite():Void
	{
		if (stageData.sprites.length == 0)
			return;
		var name = stageData.sprites[curSpriteIndex].name;
		stageData.sprites.splice(curSpriteIndex, 1);
		if (curSpriteIndex >= stageData.sprites.length)
			curSpriteIndex = Math.floor(Math.max(0, stageData.sprites.length - 1));
		rebuildStageSprites();
		syncSpriteFields();
		setStatus("Removed sprite: " + name);
	}

	function moveSpriteOrder(dir:Int):Void
	{
		var len = stageData.sprites.length;
		if (len <= 1)
			return;
		var newIdx = curSpriteIndex + dir;
		if (newIdx < 0 || newIdx >= len)
			return;
		var tmp = stageData.sprites[curSpriteIndex];
		stageData.sprites[curSpriteIndex] = stageData.sprites[newIdx];
		stageData.sprites[newIdx] = tmp;
		curSpriteIndex = newIdx;
		rebuildStageSprites();
		syncSpriteFields();
	}

	function selectTarget(t:String):Void
	{
		targetType = t;
		if (targetDropDown != null)
			targetDropDown.selectedLabel = t;
		syncPositionSteppers();
	}

	function focusCameraOn(who:String):Void
	{
		switch (who)
		{
			case "bf":
				var m = boyfriend.getMidpoint();
				camFollow.setPosition(m.x - 100 + stageData.cameraBoyfriend[0], m.y - 100 + stageData.cameraBoyfriend[1]);
			case "dad":
				var m = dad.getMidpoint();
				camFollow.setPosition(m.x + 150 + stageData.cameraOpponent[0], m.y - 100 + stageData.cameraOpponent[1]);
			case "gf":
				var m = gf.getMidpoint();
				camFollow.setPosition(m.x + stageData.cameraGirlfriend[0], m.y + stageData.cameraGirlfriend[1]);
		}
		camGame.zoom = stageData.defaultZoom;
	}

	function updateCamMarkers():Void
	{
		camMarkerBF.visible = showCamMarkers;
		camMarkerDad.visible = showCamMarkers;
		camMarkerGF.visible = showCamMarkers;

		var bfm = boyfriend.getMidpoint();
		camMarkerBF.setPosition(bfm.x - 100 + stageData.cameraBoyfriend[0] - 10, bfm.y - 100 + stageData.cameraBoyfriend[1] - 10);

		var dm = dad.getMidpoint();
		camMarkerDad.setPosition(dm.x + 150 + stageData.cameraOpponent[0] - 10, dm.y - 100 + stageData.cameraOpponent[1] - 10);

		var gm = gf.getMidpoint();
		camMarkerGF.setPosition(gm.x + stageData.cameraGirlfriend[0] - 10, gm.y + stageData.cameraGirlfriend[1] - 10);
	}

	function updateViewportFrame():Void
	{
		frameTop.visible = showFrame;
		frameBottom.visible = showFrame;
		frameLeft.visible = showFrame;
		frameRight.visible = showFrame;
		if (!showFrame)
			return;
		var ratio = stageData.defaultZoom > 0 ? (camGame.zoom / stageData.defaultZoom) : 1;
		var w = FlxG.width * ratio;
		var h = FlxG.height * ratio;
		var cx = FlxG.width * 0.5;
		var cy = FlxG.height * 0.5;
		var left = cx - w * 0.5;
		var top = cy - h * 0.5;

		frameTop.setGraphicSize(Std.int(Math.max(1, w)), 3);
		frameTop.updateHitbox();
		frameTop.setPosition(left, top);

		frameBottom.setGraphicSize(Std.int(Math.max(1, w)), 3);
		frameBottom.updateHitbox();
		frameBottom.setPosition(left, top + h - 3);

		frameLeft.setGraphicSize(3, Std.int(Math.max(1, h)));
		frameLeft.updateHitbox();
		frameLeft.setPosition(left, top);

		frameRight.setGraphicSize(3, Std.int(Math.max(1, h)));
		frameRight.updateHitbox();
		frameRight.setPosition(left + w - 3, top);
	}

	function syncAllUI():Void
	{
		if (stageNameInput != null)
			stageNameInput.text = stageData.name;
		if (zoomStepper != null)
			zoomStepper.value = stageData.defaultZoom;
		if (pixelCheck != null)
			pixelCheck.checked = stageData.isPixelStage;
		if (hideGfCheck != null)
			hideGfCheck.checked = stageData.hideGirlfriend;
		syncPositionSteppers();
		syncSpriteFields();
	}

	function syncPositionSteppers():Void
	{
		if (posXStepper == null || posYStepper == null)
			return;
		switch (targetType)
		{
			case "bf":
				posXStepper.value = stageData.boyfriend[0];
				posYStepper.value = stageData.boyfriend[1];
			case "gf":
				posXStepper.value = stageData.girlfriend[0];
				posYStepper.value = stageData.girlfriend[1];
			case "dad":
				posXStepper.value = stageData.opponent[0];
				posYStepper.value = stageData.opponent[1];
			case "camBF":
				posXStepper.value = stageData.cameraBoyfriend[0];
				posYStepper.value = stageData.cameraBoyfriend[1];
			case "camGF":
				posXStepper.value = stageData.cameraGirlfriend[0];
				posYStepper.value = stageData.cameraGirlfriend[1];
			case "camDad":
				posXStepper.value = stageData.cameraOpponent[0];
				posYStepper.value = stageData.cameraOpponent[1];
			case "sprite":
				var s = getSelectedSpriteData();
				if (s != null)
				{
					posXStepper.value = s.x;
					posYStepper.value = s.y;
				}
		}
	}

	function syncSpriteFields():Void
	{
		var s = getSelectedSpriteData();
		if (s == null)
			return;
		if (sprNameInput != null)
			sprNameInput.text = s.name;
		if (sprImageInput != null)
			sprImageInput.text = s.image;
		if (sprLibInput != null)
			sprLibInput.text = s.library;
		if (sprLayerDropDown != null)
			sprLayerDropDown.selectedLabel = s.layer;
		if (sprXStepper != null)
			sprXStepper.value = s.x;
		if (sprYStepper != null)
			sprYStepper.value = s.y;
		if (sprScrollXStepper != null)
			sprScrollXStepper.value = s.scrollX;
		if (sprScrollYStepper != null)
			sprScrollYStepper.value = s.scrollY;
		if (sprScaleXStepper != null)
			sprScaleXStepper.value = s.scaleX;
		if (sprScaleYStepper != null)
			sprScaleYStepper.value = s.scaleY;
		if (sprAlphaStepper != null)
			sprAlphaStepper.value = s.alpha;
		if (sprAACheck != null)
			sprAACheck.checked = s.antialiasing;
		if (sprFlipXCheck != null)
			sprFlipXCheck.checked = s.flipX;
		if (sprFlipYCheck != null)
			sprFlipYCheck.checked = s.flipY;
		if (sprAnimCheck != null)
			sprAnimCheck.checked = s.animated;
		if (sprAnimNameInput != null)
			sprAnimNameInput.text = s.animName;
		if (sprAnimPrefixInput != null)
			sprAnimPrefixInput.text = s.animPrefix;
		if (sprAnimFpsStepper != null)
			sprAnimFpsStepper.value = s.animFps;
		if (sprAnimLoopCheck != null)
			sprAnimLoopCheck.checked = s.animLoop;
		if (spriteDropDown != null)
			spriteDropDown.selectedLabel = s.name;
	}

	function refreshSpriteDropdown():Void
	{
		if (spriteDropDown == null)
			return;
		var names:Array<String> = [];
		for (s in stageData.sprites)
			names.push(s.name);
		if (names.length == 0)
			names.push("");
		spriteDropDown.setData(FlxUIDropDownMenu.makeStrIdLabelArray(names, true));
		var cur = getSelectedSpriteData();
		if (cur != null)
			spriteDropDown.selectedLabel = cur.name;
	}

	function syncSpriteInputsToData():Void
	{
		if (stageNameInput != null && stageNameInput.text.trim().length > 0)
			stageData.name = stageNameInput.text.trim();

		var s = getSelectedSpriteData();
		if (s == null)
			return;
		if (sprNameInput != null && sprNameInput.text.trim().length > 0)
			s.name = sprNameInput.text.trim();
		if (sprImageInput != null && sprImageInput.text.trim().length > 0)
			s.image = sprImageInput.text.trim();
		if (sprLibInput != null)
			s.library = sprLibInput.text.trim().length > 0 ? sprLibInput.text.trim() : 'shared';
		if (sprAnimNameInput != null)
			s.animName = sprAnimNameInput.text.trim().length > 0 ? sprAnimNameInput.text.trim() : 'idle';
		if (sprAnimPrefixInput != null)
			s.animPrefix = sprAnimPrefixInput.text.trim();
		if (sprAnimFpsStepper != null)
			s.animFps = Std.int(Math.max(1, sprAnimFpsStepper.value));
	}

	function applyTargetXY(x:Float, y:Float):Void
	{
		switch (targetType)
		{
			case "bf":
				stageData.boyfriend = [Math.round(x), Math.round(y)];
				boyfriend.setPosition(stageData.boyfriend[0], stageData.boyfriend[1]);
				updateCamMarkers();
			case "gf":
				stageData.girlfriend = [Math.round(x), Math.round(y)];
				gf.setPosition(stageData.girlfriend[0], stageData.girlfriend[1]);
				updateCamMarkers();
			case "dad":
				stageData.opponent = [Math.round(x), Math.round(y)];
				dad.setPosition(stageData.opponent[0], stageData.opponent[1]);
				updateCamMarkers();
			case "camBF":
				stageData.cameraBoyfriend = [Math.round(x), Math.round(y)];
				updateCamMarkers();
			case "camGF":
				stageData.cameraGirlfriend = [Math.round(x), Math.round(y)];
				updateCamMarkers();
			case "camDad":
				stageData.cameraOpponent = [Math.round(x), Math.round(y)];
				updateCamMarkers();
			case "sprite":
				var s = getSelectedSpriteData();
				if (s != null)
				{
					s.x = Math.round(x);
					s.y = Math.round(y);
					applySpriteProps(curSpriteIndex);
					if (sprXStepper != null)
						sprXStepper.value = s.x;
					if (sprYStepper != null)
						sprYStepper.value = s.y;
				}
		}
	}

	function getTargetXY():FlxPoint
	{
		switch (targetType)
		{
			case "bf":
				return FlxPoint.get(stageData.boyfriend[0], stageData.boyfriend[1]);
			case "gf":
				return FlxPoint.get(stageData.girlfriend[0], stageData.girlfriend[1]);
			case "dad":
				return FlxPoint.get(stageData.opponent[0], stageData.opponent[1]);
			case "camBF":
				return FlxPoint.get(stageData.cameraBoyfriend[0], stageData.cameraBoyfriend[1]);
			case "camGF":
				return FlxPoint.get(stageData.cameraGirlfriend[0], stageData.cameraGirlfriend[1]);
			case "camDad":
				return FlxPoint.get(stageData.cameraOpponent[0], stageData.cameraOpponent[1]);
			case "sprite":
				var s = getSelectedSpriteData();
				if (s != null)
					return FlxPoint.get(s.x, s.y);
		}
		return FlxPoint.get(0, 0);
	}

	function saveStageJson():Void
	{
		syncSpriteInputsToData();
		var jsonStr = Json.stringify(stageData, null, "  ");
		if (jsonStr != null && jsonStr.length > 0)
		{
			_saveFile = new FileReference();
			_saveFile.addEventListener(Event.COMPLETE, onSaveComplete);
			_saveFile.addEventListener(Event.CANCEL, onSaveCancel);
			_saveFile.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
			_saveFile.save(jsonStr, stageData.name + ".json");
		}
	}

	function exportHaxeSnippet():Void
	{
		syncSpriteInputsToData();
		var out = "// --- Stage.hx case ---\n";
		out += "case '" + stageData.name + "':\n{\n";
		out += "\tcamZoom = " + stageData.defaultZoom + ";\n";
		for (sd in stageData.sprites)
		{
			var vName = sd.name.replace(" ", "_").replace("-", "_");
			out += "\tvar " + vName + ":FlxSprite = new FlxSprite(" + sd.x + ", " + sd.y + ")";
			if (sd.animated && sd.animPrefix.length > 0)
			{
				out += ";\n\t" + vName + ".frames = Paths.getSparrowAtlas('" + sd.image + "', '" + sd.library + "');\n";
				out += "\t" + vName + ".animation.addByPrefix('" + sd.animName + "', '" + sd.animPrefix + "', " + sd.animFps + ", " + sd.animLoop + ");\n";
				out += "\t" + vName + ".animation.play('" + sd.animName + "');\n";
			}
			else
			{
				out += ".loadGraphic(Paths.image('" + sd.image + "', '" + sd.library + "'));\n";
			}
			out += "\t" + vName + ".scrollFactor.set(" + sd.scrollX + ", " + sd.scrollY + ");\n";
			if (sd.scaleX != 1 || sd.scaleY != 1)
			{
				out += "\t" + vName + ".scale.set(" + sd.scaleX + ", " + sd.scaleY + ");\n";
				out += "\t" + vName + ".updateHitbox();\n";
			}
			if (sd.alpha != 1)
				out += "\t" + vName + ".alpha = " + sd.alpha + ";\n";
			if (sd.flipX)
				out += "\t" + vName + ".flipX = true;\n";
			if (sd.flipY)
				out += "\t" + vName + ".flipY = true;\n";
			out += "\t" + vName + ".antialiasing = " + (sd.antialiasing ? "FlxG.save.data.antialiasing" : "false") + ";\n";
			out += "\tswagBacks['" + sd.name + "'] = " + vName + ";\n";
			switch (sd.layer)
			{
				case 'frontGF':
					out += "\tlayInFront[0].push(" + vName + ");\n\n";
				case 'frontDad':
					out += "\tlayInFront[1].push(" + vName + ");\n\n";
				case 'frontBF':
					out += "\tlayInFront[2].push(" + vName + ");\n\n";
				default:
					out += "\ttoAdd.push(" + vName + ");\n\n";
			}
		}
		out += "}\n\n";
		out += "// --- PlayState.hx repositioning ---\n";
		out += "case '" + stageData.name + "':\n";
		out += "\tboyfriend.setPosition(" + stageData.boyfriend[0] + ", " + stageData.boyfriend[1] + ");\n";
		out += "\tgf.setPosition(" + stageData.girlfriend[0] + ", " + stageData.girlfriend[1] + ");\n";
		out += "\tdad.setPosition(" + stageData.opponent[0] + ", " + stageData.opponent[1] + ");\n";
		if (stageData.hideGirlfriend)
			out += "\tgf.visible = false;\n";

		_saveFile = new FileReference();
		_saveFile.addEventListener(Event.COMPLETE, onSaveComplete);
		_saveFile.addEventListener(Event.CANCEL, onSaveCancel);
		_saveFile.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_saveFile.save(out, stageData.name + "_haxe_snippet.txt");
	}

	function loadStageJsonDialog():Void
	{
		_loadFile = new FileReference();
		_loadFile.addEventListener(Event.SELECT, onLoadSelect);
		_loadFile.addEventListener(Event.CANCEL, onLoadCancel);
		_loadFile.addEventListener(IOErrorEvent.IO_ERROR, onLoadError);
		_loadFile.browse([new FileFilter("Stage JSON (*.json)", "*.json")]);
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
			stageData = EditorData.normalizeStageData(parsed, daStage);
			daStage = stageData.name;
			curSpriteIndex = 0;
			rebuildStageSprites();
			applyStageCharacterPositions();
			camGame.zoom = stageData.defaultZoom;
			syncAllUI();
			updateCamMarkers();
			setStatus("Loaded stage JSON: " + stageData.name);
		}
		catch (e:Dynamic)
		{
			setStatus("Invalid stage JSON!");
		}
		cleanupLoadFile();
	}

	function onLoadCancel(_):Void cleanupLoadFile();

	function onLoadError(_):Void
	{
		setStatus("Error loading stage JSON");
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
		setStatus("Saved successfully!");
		cleanupSaveFile();
	}

	function onSaveCancel(_):Void cleanupSaveFile();

	function onSaveError(_):Void
	{
		setStatus("Save error!");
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

	function addHelpText():Void
	{
		var txt = "Controls:\n"
			+ "Left-Drag : Move Target\n"
			+ "Right-Drag / I/J/K/L : Pan Cam\n"
			+ "Q/E / Wheel : Zoom | R : Reset Zoom\n"
			+ "1/2/3 : Select BF / GF / Dad\n"
			+ "Tab : Cycle Target\n"
			+ "Arrows : Nudge x1 (Shift x10)\n"
			+ "Ctrl+S : Save JSON | F1 : Hide Help\n"
			+ "ESC : Exit";
		helpText = new FlxText(12, 0, 320, txt, 13);
		helpText.setFormat("VCR OSD Mono", 13, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		helpText.y = FlxG.height - helpText.height - 12;
		helpText.scrollFactor.set();
		helpText.cameras = [camHUD];
		helpText.visible = showHelp;
		add(helpText);
	}

	function setStatus(msg:String):Void
	{
		if (statusText != null)
			statusText.text = msg;
		statusTimer = 3.5;
	}

	override function getEvent(id:String, sender:Dynamic, data:Dynamic, ?params:Array<Dynamic>)
	{
		if (id == FlxUINumericStepper.CHANGE_EVENT && (sender is FlxUINumericStepper))
		{
			var st:FlxUINumericStepper = cast sender;
			switch (st.name)
			{
				case 'stage_zoom':
					stageData.defaultZoom = st.value;
					camGame.zoom = st.value;
				case 'target_x':
					var cur = getTargetXY();
					applyTargetXY(st.value, cur.y);
					cur.put();
				case 'target_y':
					var cur = getTargetXY();
					applyTargetXY(cur.x, st.value);
					cur.put();
				case 'spr_x':
					var s = getSelectedSpriteData();
					if (s != null)
					{
						s.x = st.value;
						applySpriteProps(curSpriteIndex);
						if (targetType == 'sprite')
							syncPositionSteppers();
					}
				case 'spr_y':
					var s = getSelectedSpriteData();
					if (s != null)
					{
						s.y = st.value;
						applySpriteProps(curSpriteIndex);
						if (targetType == 'sprite')
							syncPositionSteppers();
					}
				case 'spr_alpha':
					var s = getSelectedSpriteData();
					if (s != null)
					{
						s.alpha = st.value;
						applySpriteProps(curSpriteIndex);
					}
				case 'spr_scrollx':
					var s = getSelectedSpriteData();
					if (s != null)
					{
						s.scrollX = st.value;
						applySpriteProps(curSpriteIndex);
					}
				case 'spr_scrolly':
					var s = getSelectedSpriteData();
					if (s != null)
					{
						s.scrollY = st.value;
						applySpriteProps(curSpriteIndex);
					}
				case 'spr_scalex':
					var s = getSelectedSpriteData();
					if (s != null)
					{
						s.scaleX = st.value;
						applySpriteProps(curSpriteIndex);
					}
				case 'spr_scaley':
					var s = getSelectedSpriteData();
					if (s != null)
					{
						s.scaleY = st.value;
						applySpriteProps(curSpriteIndex);
					}
				case 'spr_fps':
					var s = getSelectedSpriteData();
					if (s != null)
						s.animFps = Std.int(st.value);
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

		syncSpriteInputsToData();
		updateViewportFrame();

		var curXY = getTargetXY();
		var labelName = targetType == "sprite" && getSelectedSpriteData() != null ? "sprite (" + getSelectedSpriteData().name + ")" : targetType;
		infoText.text = "Stage: " + stageData.name + "  |  Zoom: " + HelperFunctions.truncateFloat(camGame.zoom, 2) + "\nTarget: " + labelName
			+ "  [" + Math.round(curXY.x) + ", " + Math.round(curXY.y) + "]";
		curXY.put();

		var typing = isTyping();
		var overUI = isMouseOverUI();

		// Zoom wheel
		if (!overUI && FlxG.mouse.wheel != 0)
			camGame.zoom = FlxMath.bound(camGame.zoom + FlxG.mouse.wheel * 0.08, 0.2, 2.5);

		// Left-drag target
		if (!overUI && !typing && FlxG.mouse.justPressed)
		{
			dragging = true;
			var sp = FlxG.mouse.getScreenPosition(camHUD);
			dragStartMouse.set(sp.x, sp.y);
			var p = getTargetXY();
			dragStartObjPos.set(p.x, p.y);
			p.put();
		}
		if (dragging)
		{
			if (FlxG.mouse.pressed)
			{
				var sp = FlxG.mouse.getScreenPosition(camHUD);
				var dx = (sp.x - dragStartMouse.x) / camGame.zoom;
				var dy = (sp.y - dragStartMouse.y) / camGame.zoom;
				applyTargetXY(dragStartObjPos.x + dx, dragStartObjPos.y + dy);
				syncPositionSteppers();
			}
			else
			{
				dragging = false;
			}
		}

		// Right-drag pan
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
				saveStageJson();

			if (FlxG.keys.justPressed.E)
				camGame.zoom = FlxMath.bound(camGame.zoom + 0.1, 0.2, 2.5);
			if (FlxG.keys.justPressed.Q)
				camGame.zoom = FlxMath.bound(camGame.zoom - 0.1, 0.2, 2.5);
			if (FlxG.keys.justPressed.R)
				camGame.zoom = stageData.defaultZoom;

			if (FlxG.keys.justPressed.ONE)
				selectTarget("bf");
			if (FlxG.keys.justPressed.TWO)
				selectTarget("gf");
			if (FlxG.keys.justPressed.THREE)
				selectTarget("dad");

			if (FlxG.keys.justPressed.TAB)
			{
				var order = ["bf", "gf", "dad", "camBF", "camGF", "camDad", "sprite"];
				var idx = order.indexOf(targetType);
				selectTarget(order[(idx + 1) % order.length]);
			}

			var panSpeed:Float = FlxG.keys.pressed.SHIFT ? 850 : 400;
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

			var upP = FlxG.keys.justPressed.UP;
			var downP = FlxG.keys.justPressed.DOWN;
			var leftP = FlxG.keys.justPressed.LEFT;
			var rightP = FlxG.keys.justPressed.RIGHT;

			if (upP || downP || leftP || rightP)
			{
				var mult = FlxG.keys.pressed.SHIFT ? 10 : 1;
				var p = getTargetXY();
				if (upP)
					p.y -= mult;
				if (downP)
					p.y += mult;
				if (leftP)
					p.x -= mult;
				if (rightP)
					p.x += mult;
				applyTargetXY(p.x, p.y);
				p.put();
				syncPositionSteppers();
			}
		}
		else
		{
			camFollow.velocity.set(0, 0);
		}

		super.update(elapsed);
	}
}
