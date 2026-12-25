package;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;

#if windows
import Discord.DiscordClient;
#end

class EditorsMenuState extends MusicBeatState
{
	var options:Array<String> = [
		'Chart Editor',
		'Offset Editor',
		'Character Editor',
		'Stage Editor'
	];

	var descriptions:Array<String> = [
		'Create and edit song charts with waveform, snaps, undo/redo, and hitsounds.',
		'Adjust animation offsets with ghost preview, drag & drop, and save *Offsets.txt.',
		'Create and edit characters, animations, offsets, icons, scale, and health bar color.',
		'Arrange stage layers, sprites, parallax, camera markers, and character positions.'
	];

	private var grpOptions:FlxTypedGroup<Alphabet>;
	private var curSelected:Int = 0;
	private var descText:FlxText;

	override function create()
	{
		#if windows
		DiscordClient.changePresence("In the Editors Menu", null);
		#end

		FlxG.mouse.visible = false;

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xFF35354A;
		bg.setGraphicSize(Std.int(bg.width * 1.1));
		bg.updateHitbox();
		bg.screenCenter();
		bg.antialiasing = FlxG.save.data.antialiasing;
		add(bg);

		var title:FlxText = new FlxText(0, 32, FlxG.width, "EDITORS", 38);
		title.setFormat("VCR OSD Mono", 38, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		title.borderSize = 2;
		title.scrollFactor.set();
		add(title);

		grpOptions = new FlxTypedGroup<Alphabet>();
		add(grpOptions);

		for (i in 0...options.length)
		{
			var item:Alphabet = new Alphabet(0, (70 * i) + 30, options[i], true, false);
			item.isMenuItem = true;
			item.targetY = i;
			grpOptions.add(item);
		}

		var descBG:FlxSprite = new FlxSprite(0, FlxG.height - 64).makeGraphic(FlxG.width, 64, 0xAA000000);
		descBG.scrollFactor.set();
		add(descBG);

		descText = new FlxText(20, FlxG.height - 50, FlxG.width - 40, "", 20);
		descText.setFormat("VCR OSD Mono", 20, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		descText.scrollFactor.set();
		add(descText);

		changeSelection(0);

		super.create();
	}

	override function update(elapsed:Float)
	{
		if (FlxG.keys.justPressed.UP || controls.UP_P)
		{
			FlxG.sound.play(Paths.sound('scrollMenu'));
			changeSelection(-1);
		}

		if (FlxG.keys.justPressed.DOWN || controls.DOWN_P)
		{
			FlxG.sound.play(Paths.sound('scrollMenu'));
			changeSelection(1);
		}

		if (controls.BACK)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			FlxG.switchState(new MainMenuState());
		}

		if (controls.ACCEPT)
		{
			FlxG.sound.play(Paths.sound('confirmMenu'));
			switch (options[curSelected])
			{
				case 'Chart Editor':
					FlxG.switchState(new ChartingState(true));
				case 'Offset Editor':
					FlxG.switchState(new AnimationDebug('bf', true));
				case 'Character Editor':
					FlxG.switchState(new CharacterEditorState('bf', true));
				case 'Stage Editor':
					FlxG.switchState(new StageEditorState('stage', 'gf', 'bf', 'dad', true));
			}
		}

		super.update(elapsed);
	}

	function changeSelection(change:Int = 0):Void
	{
		curSelected += change;
		if (curSelected < 0)
			curSelected = options.length - 1;
		if (curSelected >= options.length)
			curSelected = 0;

		var i:Int = 0;
		for (item in grpOptions.members)
		{
			item.targetY = i - curSelected;
			i++;
			item.alpha = (item.targetY == 0) ? 1 : 0.6;
		}

		descText.text = descriptions[curSelected];
	}
}
