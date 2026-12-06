package;

import Controls.KeyboardScheme;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.input.keyboard.FlxKey;
import flixel.text.FlxText;
import flixel.util.FlxColor;

class ControlsSubState extends FlxSubState
{
	var selected:Int = 0;
	var waiting:Bool = false;
	var opening:Bool = true;
	var message:String = "";
	var labels:Array<FlxText> = [];
	var help:FlxText;
	var keys:Array<FlxKey>;
	var controls:Controls;

	public function new()
	{
		super();
		controls = PlayerSettings.player1.controls;
		keys = Controls.savedGameplayKeys();
		if (keys == null)
			keys = defaultKeys();

		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xEE000000));
		var title = new FlxText(50, 35, FlxG.width - 100, "Gameplay Keybinds", 32);
		add(title);
		for (i in 0...5)
		{
			var label = new FlxText(80, 110 + i * 70, FlxG.width - 160, "", 26);
			labels.push(label);
			add(label);
		}
		help = new FlxText(50, 500, FlxG.width - 100, "", 20);
		add(help);
		refresh();
	}

	function defaultKeys():Array<FlxKey>
	{
		#if (haxe >= "4.0.0")
		return FlxG.save.data.dfjk ? [FlxKey.D, FlxKey.F, FlxKey.J, FlxKey.K] : [FlxKey.A, FlxKey.S, FlxKey.W, FlxKey.D];
		#else
		return [FlxKey.A, FlxKey.S, FlxKey.W, FlxKey.D];
		#end
	}

	function refresh():Void
	{
		var names = ["Left", "Down", "Up", "Right"];
		for (i in 0...4)
			labels[i].text = names[i] + ": " + String.fromCharCode(cast keys[i]);
		labels[4].text = "Reset to " + (FlxG.save.data.dfjk ? "DFJK" : "WASD");
		for (i in 0...labels.length)
			labels[i].color = i == selected ? FlxColor.YELLOW : FlxColor.WHITE;
		help.text = waiting
			? "Press a letter for " + names[selected] + ". Escape or Backspace cancels.\n" + message
			: "Up/Down: select   Enter: change   Escape: back\nArrow keys always work. Changing a preset clears custom keys.";
	}

	function apply():Void
	{
		controls.setKeyboardScheme(FlxG.save.data.dfjk ? KeyboardScheme.Solo : KeyboardScheme.Duo(true), true);
		controls.applySavedGameplayKeys();
		FlxG.save.flush();
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (opening)
		{
			opening = false;
			return;
		}
		if (waiting)
		{
			if (controls.BACK)
			{
				waiting = false;
				message = "";
				refresh();
				return;
			}
			var key:FlxKey = FlxG.keys.firstJustPressed();
			if (key == FlxKey.NONE)
				return;
			if (!Controls.isAllowedGameplayKey(key))
			{
				message = "Use a letter other than G, H, P, R, X or Z.";
				refresh();
				return;
			}
			var other = keys.indexOf(key);
			if (other != -1)
				keys[other] = keys[selected];
			keys[selected] = key;
			FlxG.save.data.gameplayKeys = [for (laneKey in keys) (laneKey : Int)];
			apply();
			waiting = false;
			message = "";
			refresh();
			return;
		}

		if (controls.BACK)
		{
			close();
			return;
		}
		if (controls.UP_P)
			selected = (selected + 4) % 5;
		if (controls.DOWN_P)
			selected = (selected + 1) % 5;
		if (controls.ACCEPT)
		{
			if (selected == 4)
			{
				FlxG.save.data.gameplayKeys = null;
				keys = defaultKeys();
				apply();
			}
			else
				waiting = true;
		}
		refresh();
	}
}
