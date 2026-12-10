package;

#if windows
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;

class OnlineState extends MusicBeatState
{
	var choices:Array<String> = ["JOIN", "HOST", "FIND", "SERVER", "MOD DOWNLOADER", "LOCAL CO-OP"];
	var descriptions:Array<String> = [
		"Join a room using its code.",
		"Create a room on the selected server.",
		"Find public rooms on the selected server.",
		"Configure the LAN or internet relay address.",
		"Browse GameBanana mods and their files.",
		"Play both sides of a song on this computer."
	];
	var labels:Array<FlxText> = [];
	var cards:Array<FlxSprite> = [];
	var description:FlxText;
	var selected:Int = 0;
	var oldMouseVisible:Bool;

	override function create():Void
	{
		super.create();
		oldMouseVisible = FlxG.mouse.visible;
		FlxG.mouse.visible = true;
		LocalCoop.active = false;
		OnlineMenuStyle.background(this);
		var title = new FlxText(70, 45, FlxG.width - 140, "CHUD ONLINE", 42);
		title.setFormat(Paths.font("vcr.ttf"), 42, FlxColor.WHITE, LEFT);
		add(title);
		add(new FlxText(72, 105, FlxG.width - 140, "PLAY TOGETHER / ONLINE, LAN OR LOCAL", 18));
		for (i in 0...choices.length)
		{
			var x = 70 + (i % 2) * 590;
			var y = 170 + Std.int(i / 2) * 120;
			cards.push(OnlineMenuStyle.panel(this, x, y, 550, 100));
			var text = new FlxText(x + 20, y + 18, 510, "", 28);
			text.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, LEFT);
			add(text);
			labels.push(text);
			var subtitle = new FlxText(x + 20, y + 57, 510, descriptions[i], 16);
			subtitle.color = 0xffb3c6dc;
			add(subtitle);
		}
		description = new FlxText(40, FlxG.height - 105, FlxG.width - 80, "", 20);
		description.setFormat("VCR OSD Mono", 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(description);
		var help = new FlxText(70, FlxG.height - 48, FlxG.width - 140, "ARROWS: SELECT    ENTER: OPEN    ESC: BACK    MOUSE: CLICK", 16);
		help.color = 0xffb3c6dc;
		add(help);
		refresh();
	}

	function refresh():Void
	{
		for (i in 0...labels.length)
		{
			labels[i].text = i == selected ? "> " + choices[i] + " <" : choices[i];
			labels[i].alpha = i == selected ? 1 : 0.65;
			labels[i].color = i == selected ? 0xff55d8ef : FlxColor.WHITE;
			cards[i].alpha = i == selected ? 1 : 0.55;
		}
		description.text = descriptions[selected];
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (controls.UP_P || controls.LEFT_P)
			selected = (selected + choices.length - 1) % choices.length;
		else if (controls.DOWN_P || controls.RIGHT_P)
			selected = (selected + 1) % choices.length;
		for (i in 0...labels.length)
			if (FlxG.mouse.overlaps(cards[i]) && FlxG.mouse.justPressed)
				selected = i;
		refresh();
		if (controls.BACK)
		{
			FlxG.switchState(new MainMenuState());
			return;
		}
		var clicked = FlxG.mouse.justPressed && FlxG.mouse.overlaps(cards[selected]);
		if (controls.ACCEPT || clicked)
		{
			switch (selected)
			{
				case 0: FlxG.switchState(new MultiplayerLobby("join"));
				case 1: FlxG.switchState(new MultiplayerLobby("host"));
				case 2: FlxG.switchState(new MultiplayerLobby("find"));
				case 3: FlxG.switchState(new MultiplayerLobby("server"));
				case 4: FlxG.switchState(new ModBrowserState(true));
				case 5: FlxG.switchState(new LocalCoopSetup());
			}
		}
	}

	override function destroy():Void
	{
		FlxG.mouse.visible = oldMouseVisible;
		super.destroy();
	}
}
#end
