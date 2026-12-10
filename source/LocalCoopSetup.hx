package;

#if windows
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.input.keyboard.FlxKey;
import flixel.text.FlxText;
import flixel.ui.FlxButton;
import flixel.util.FlxColor;

class LocalCoopSetup extends MusicBeatState
{
	var buttons:Array<FlxButton> = [];
	var status:FlxText;
	var waiting:Int = -1;
	var oldMouseVisible:Bool;
	var validControls:Bool = true;

	override function create():Void
	{
		super.create();
		Multiplayer.disconnect();
		LocalCoop.active = false;
		oldMouseVisible = FlxG.mouse.visible;
		FlxG.mouse.visible = true;
		OnlineMenuStyle.background(this);
		OnlineMenuStyle.panel(this, 50, 90, 560, 310);
		OnlineMenuStyle.panel(this, 660, 90, 560, 310);
		OnlineMenuStyle.panel(this, 50, 480, FlxG.width - 100, 130);
		var title = new FlxText(40, 35, FlxG.width - 80, "LOCAL CO-OP CONTROLS", 32);
		title.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER);
		add(title);
		add(new FlxText(70, 105, 500, "Player 1: opponent / left side", 20));
		add(new FlxText(680, 105, 500, "Player 2: boyfriend / right side", 20));
		for (i in 0...8)
		{
			var index = i;
			var laneNames = ["LEFT", "DOWN", "UP", "RIGHT"];
			var laneLabel = new FlxText(i < 4 ? 90 : 700, 165 + (i % 4) * 55, 150, laneNames[i % 4], 20);
			laneLabel.color = 0xffb3c6dc;
			add(laneLabel);
			var button = new FlxButton(i < 4 ? 260 : 870, 160 + (i % 4) * 55, "", function()
			{
				waiting = index;
				status.text = "Press a letter or arrow key. Escape cancels.";
			});
			add(button);
			buttons.push(button);
		}
		add(new FlxButton(70, 430, "Reset keys", function()
		{
			LocalCoop.keys = LocalCoop.defaults();
			LocalCoop.save();
			validControls = true;
			status.text = "Controls reset.";
			refresh();
		}));
		add(new FlxButton(200, 430, "Pick song", function()
		{
			if (waiting >= 0 || !validControls)
			{
				status.text = "Finish configuring the controls first.";
				return;
			}
			LocalCoop.active = true;
			PlayState.loadRep = false;
			FlxG.switchState(new FreeplayState());
		}));
		add(new FlxButton(330, 430, "Back", function() FlxG.switchState(new OnlineState())));
		status = new FlxText(70, 500, FlxG.width - 140, "", 18);
		status.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(status);
		try
		{
			LocalCoop.load();
		}
		catch (e:Dynamic)
		{
			validControls = false;
			status.text = Std.string(e) + " Select Reset keys to continue.";
		}
		refresh();
	}

	function keyName(key:FlxKey):String
	{
		return switch (key)
		{
			case FlxKey.LEFT: "LEFT";
			case FlxKey.DOWN: "DOWN";
			case FlxKey.UP: "UP";
			case FlxKey.RIGHT: "RIGHT";
			default: String.fromCharCode(cast key);
		};
	}

	function refresh():Void
	{
		for (i in 0...buttons.length)
			buttons[i].label.text = keyName(LocalCoop.keys[i]);
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (waiting >= 0)
		{
			var key:FlxKey = FlxG.keys.firstJustPressed();
			if (key == FlxKey.NONE)
				return;
			if (key == FlxKey.ESCAPE || key == FlxKey.BACKSPACE)
			{
				waiting = -1;
				status.text = "Key change cancelled.";
				return;
			}
			if (!LocalCoop.allowed(key))
			{
				status.text = "Use an arrow or a letter other than G, H, P, R, X or Z.";
				return;
			}
			var other = LocalCoop.keys.indexOf(key);
			if (other >= 0)
				LocalCoop.keys[other] = LocalCoop.keys[waiting];
			LocalCoop.keys[waiting] = key;
			LocalCoop.save();
			validControls = true;
			waiting = -1;
			status.text = "Controls saved.";
			refresh();
		}
		else if (controls.BACK)
			FlxG.switchState(new OnlineState());
	}

	override function destroy():Void
	{
		FlxG.mouse.visible = oldMouseVisible;
		super.destroy();
	}
}
#end
