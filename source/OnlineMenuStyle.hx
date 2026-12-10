package;

#if windows
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.FlxG;

class OnlineMenuStyle
{
	public static function background(state:FlxState):Void
	{
		var image = new FlxSprite().loadGraphic(Paths.image("menuDesat"));
		image.setGraphicSize(FlxG.width, FlxG.height);
		image.updateHitbox();
		image.color = 0xff25344d;
		state.add(image);
		state.add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xb0101524));
		state.add(new FlxSprite(0, 0).makeGraphic(FlxG.width, 5, 0xff55d8ef));
	}

	public static function panel(state:FlxState, x:Int, y:Int, width:Int, height:Int):FlxSprite
	{
		var panel = new FlxSprite(x, y).makeGraphic(width, height, 0xe01b263b);
		state.add(panel);
		state.add(new FlxSprite(x, y).makeGraphic(3, height, 0xff55d8ef));
		return panel;
	}
}
#end
