package;

#if windows
import flixel.FlxG;
import flixel.input.keyboard.FlxKey;

class LocalCoop
{
	public static var active:Bool = false;
	public static var keys:Array<FlxKey> = defaults();

	public static function defaults():Array<FlxKey>
	{
		return [FlxKey.A, FlxKey.S, FlxKey.W, FlxKey.D, FlxKey.LEFT, FlxKey.DOWN, FlxKey.UP, FlxKey.RIGHT];
	}

	public static function allowed(key:FlxKey):Bool
	{
		return Controls.isAllowedGameplayKey(key)
			|| key == FlxKey.LEFT || key == FlxKey.DOWN || key == FlxKey.UP || key == FlxKey.RIGHT;
	}

	public static function load():Void
	{
		var saved:Dynamic = FlxG.save.data.localCoopKeys;
		if (saved == null)
		{
			keys = defaults();
			return;
		}
		if (!Std.isOfType(saved, Array))
			throw "Invalid saved local co-op controls.";
		var values:Array<Dynamic> = cast saved;
		if (values.length != 8)
			throw "Local co-op needs eight distinct keys.";
		var result:Array<FlxKey> = [];
		for (value in values)
		{
			if (!Std.isOfType(value, Int))
				throw "Invalid local co-op key.";
			var key:FlxKey = cast value;
			if (!allowed(key) || result.indexOf(key) >= 0)
				throw "Local co-op keys must be valid and distinct.";
			result.push(key);
		}
		keys = result;
	}

	public static function save():Void
	{
		FlxG.save.data.localCoopKeys = [for (key in keys) (key : Int)];
		FlxG.save.flush();
	}
}
#end
