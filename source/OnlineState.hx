package;

#if windows
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;

class OnlineState extends MusicBeatState
{
	var choices:Array<String> = ["JOIN", "HOST", "FIND", "SERVER", "MOD DOWNLOADER"];
	var descriptions:Array<String> = [
		"Join a room using its code.",
		"Create a room on the selected server.",
		"Find public rooms on the selected server.",
		"Configure the LAN or internet relay address.",
		"Browse GameBanana mods and their files."
	];
	var labels:Array<FlxText> = [];
	var description:FlxText;
	var selected:Int = 0;
	var oldMouseVisible:Bool;

	override function create():Void
	{
		super.create();
		oldMouseVisible = FlxG.mouse.visible;
		FlxG.mouse.visible = true;
		var background = new FlxSprite().loadGraphic(Paths.image("menuDesat"));
		background.color = 0xff303030;
		background.screenCenter();
		add(background);
		var title = new FlxText(0, 60, FlxG.width, "CHUD ONLINE", 36);
		title.setFormat("VCR OSD Mono", 36, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(title);
		for (i in 0...choices.length)
		{
			var text = new FlxText(0, 180 + i * 55, FlxG.width, "", 36);
			text.setFormat("VCR OSD Mono", 36, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			add(text);
			labels.push(text);
		}
		description = new FlxText(40, FlxG.height - 105, FlxG.width - 80, "", 20);
		description.setFormat("VCR OSD Mono", 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(description);
		refresh();
	}

	function refresh():Void
	{
		for (i in 0...labels.length)
		{
			labels[i].text = i == selected ? "> " + choices[i] + " <" : choices[i];
			labels[i].alpha = i == selected ? 1 : 0.65;
		}
		description.text = descriptions[selected];
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (controls.UP_P)
			selected = (selected + choices.length - 1) % choices.length;
		else if (controls.DOWN_P)
			selected = (selected + 1) % choices.length;
		for (i in 0...labels.length)
			if (FlxG.mouse.y >= labels[i].y && FlxG.mouse.y < labels[i].y + labels[i].height
				&& FlxG.mouse.justPressed)
				selected = i;
		refresh();
		if (controls.BACK)
		{
			FlxG.switchState(new MainMenuState());
			return;
		}
		var clicked = FlxG.mouse.justPressed && FlxG.mouse.y >= labels[selected].y
			&& FlxG.mouse.y < labels[selected].y + labels[selected].height;
		if (controls.ACCEPT || clicked)
		{
			switch (selected)
			{
				case 0: FlxG.switchState(new MultiplayerLobby("join"));
				case 1: FlxG.switchState(new MultiplayerLobby("host"));
				case 2: FlxG.switchState(new MultiplayerLobby("find"));
				case 3: FlxG.switchState(new MultiplayerLobby("server"));
				case 4: FlxG.switchState(new ModBrowserState(true));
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
