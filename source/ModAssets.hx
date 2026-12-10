package;

#if windows
import haxe.io.Path;
import haxe.Json;
import sys.FileSystem;
import sys.io.File;
import openfl.display.BitmapData;
import openfl.media.Sound;
import flixel.graphics.frames.FlxAtlasFrames;

class ModAssets
{
	public static var directory(default, null):String;
	public static var songs(default, null):Array<String> = [];
	public static var warning(default, null):String = "";

	public static function activate(path:String):Void
	{
		var manifest:Dynamic = Json.parse(File.getContent(Path.join([path, "chud-mod.json"])));
		if (manifest == null || !Std.isOfType(manifest.songs, Array) || !Std.isOfType(manifest.warning, String))
			throw "Invalid installed mod manifest.";
		var names:Array<Dynamic> = cast manifest.songs;
		var result:Array<String> = [];
		for (name in names)
		{
			if (!Std.isOfType(name, String) || !~/^[a-z0-9][a-z0-9-]*$/.match(name))
				throw "Invalid installed mod song name.";
			result.push(name);
		}
		directory = path;
		songs = result;
		warning = manifest.warning;
	}

	public static function clear():Void
	{
		directory = null;
		songs = [];
		warning = "";
	}

	public static function path(relative:String):String
	{
		if (directory == null || relative == null || relative.indexOf("\\") >= 0 || relative.indexOf(":") >= 0
			|| StringTools.startsWith(relative, "/"))
			return null;
		for (part in relative.split("/"))
			if (part == ".." || part == "." || part.length == 0)
				return null;
		var candidate = Path.join([directory, relative]);
		return FileSystem.exists(candidate) && !FileSystem.isDirectory(candidate) ? candidate : null;
	}

	public static function text(relative:String):String
	{
		var file = path(relative);
		return file == null ? null : File.getContent(file);
	}

	public static function atlas(image:String):FlxAtlasFrames
	{
		var png = path("images/" + image + ".png");
		var xml = text("images/" + image + ".xml");
		if (png == null || xml == null)
			throw 'Missing mod character atlas: $image';
		return FlxAtlasFrames.fromSparrow(BitmapData.fromFile(png), xml);
	}

	public static function audio(song:String, voices:Bool):Sound
	{
		var file = path("songs/" + song.toLowerCase() + "/" + (voices ? "Voices.ogg" : "Inst.ogg"));
		if (file == null)
			throw 'Missing mod audio for $song.';
		return Sound.fromFile(file);
	}
}
#end
