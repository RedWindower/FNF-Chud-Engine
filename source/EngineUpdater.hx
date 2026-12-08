package;

#if windows
import haxe.Json;
import haxe.io.BytesInput;
import haxe.io.Path;
import haxe.zip.Reader;
import sys.FileSystem;
import sys.io.File;
import sys.thread.Deque;
import sys.thread.Thread;
using StringTools;

typedef UpdateCheck = {
	var version:String;
	var url:String;
	var error:String;
}

class EngineUpdater
{
	public static inline var RELEASES = "https://github.com/RedWindower/FNF-Chud-Engine/releases/latest";
	static inline var API = "https://api.github.com/repos/RedWindower/FNF-Chud-Engine/releases/latest";
	static inline var ASSET = "bin.zip";
	static var checks:Deque<UpdateCheck> = new Deque<UpdateCheck>();
	static var started:Bool = false;
	public static var downloadUrl:String;
	public static var latestVersion:String;
	public static var currentVersion:String;

	public static function check(version:String):Void
	{
		if (started)
			return;
		started = true;
		currentVersion = version;
		Thread.create(function()
		{
			var result:UpdateCheck = {version: null, url: null, error: null};
			try
			{
				var http = new haxe.Http(API);
				http.setHeader("User-Agent", "Chud-Engine-Updater");
				http.onData = function(data:String)
				{
					try
					{
						var release:Dynamic = Json.parse(data);
						if (!Std.isOfType(release.tag_name, String) || !Std.isOfType(release.assets, Array))
							throw "Invalid release information.";
						result.version = release.tag_name;
						var assets:Array<Dynamic> = cast release.assets;
						for (asset in assets)
							if (asset.name == ASSET && Std.isOfType(asset.browser_download_url, String))
								result.url = asset.browser_download_url;
					}
					catch (e:Dynamic)
						result.error = "Invalid release information: " + Std.string(e);
				};
				http.onError = function(error:String) result.error = error;
				http.request(false);
			}
			catch (e:Dynamic)
				result.error = Std.string(e);
			checks.add(result);
		});
	}

	public static function poll():Null<UpdateCheck>
	{
		var result = checks.pop(false);
		if (result != null && result.error == null)
		{
			latestVersion = result.version;
			downloadUrl = result.url;
		}
		return result;
	}

	public static function isNewer(latest:String, current:String):Bool
	{
		var a = versionParts(latest);
		var b = versionParts(current);
		if (a == null || b == null)
			throw 'Cannot compare release version "$latest" with installed version "$current".';
		var count = Std.int(Math.max(a.length, b.length));
		for (i in 0...count)
		{
			var av = i < a.length ? a[i] : 0;
			var bv = i < b.length ? b[i] : 0;
			if (av != bv)
				return av > bv;
		}
		return false;
	}

	static function versionParts(value:String):Array<Int>
	{
		if (value == null)
			return null;
		value = value.trim();
		if (value.startsWith("v") || value.startsWith("V"))
			value = value.substr(1);
		var parts = value.split(".");
		var numbers:Array<Int> = [];
		var digits = ~/^[0-9]+$/;
		for (part in parts)
		{
			if (!digits.match(part) || part.length > 8)
				return null;
			numbers.push(Std.parseInt(part));
		}
		return numbers;
	}

	public static function download(onProgress:Float->Void, onReady:String->Void, onError:String->Void):Void
	{
		if (downloadUrl == null || !downloadUrl.startsWith("https://github.com/RedWindower/FNF-Chud-Engine/releases/download/"))
		{
			onError('Release does not contain a valid $ASSET download.');
			return;
		}
		var request = new lime.net.HTTPRequest<lime.utils.Bytes>(downloadUrl);
		request.followRedirects = true;
		var future = request.load();
		future.onProgress(function(loaded:Int, total:Int)
		{
			if (total > 0)
				onProgress(loaded / total);
		});
		future.onError(function(error:Dynamic) onError("Download failed: " + Std.string(error)));
		future.onComplete(function(bytes:lime.utils.Bytes)
		{
			try
			{
				onReady(prepare(bytes));
			}
			catch (e:Dynamic)
			{
				onError("Could not prepare update: " + Std.string(e));
			}
		});
	}

	static function mkdir(path:String):Void
	{
		if (FileSystem.exists(path))
		{
			if (!FileSystem.isDirectory(path))
				throw 'Not a directory: $path';
			return;
		}
		var parent = Path.directory(path);
		if (parent != path && parent.length > 0)
			mkdir(parent);
		FileSystem.createDirectory(path);
	}

	static function safeName(name:String):String
	{
		name = name.replace("\\", "/");
		if (name.startsWith("/") || name.indexOf(":") != -1)
			throw 'Unsafe ZIP path: $name';
		for (part in name.split("/"))
			if (part == "." || part == ".." || part.indexOf("\x00") != -1 || part.endsWith(".") || part.endsWith(" "))
				throw 'Unsafe ZIP path: $name';
		return name;
	}

	static function prepare(bytes:lime.utils.Bytes):String
	{
		var entries = Reader.readZip(new BytesInput(haxe.io.Bytes.ofData(bytes.getData())));
		if (entries == null || entries.length == 0)
			throw "The update ZIP is empty.";
		var root:String = null;
		var commonRoot = true;
		var total:Float = 0;
		for (entry in entries)
		{
			var name = safeName(entry.fileName);
			var slash = name.indexOf("/");
			if (slash < 0)
				commonRoot = false;
			else if (root == null)
				root = name.substr(0, slash);
			else if (root != name.substr(0, slash))
				commonRoot = false;
			if (entry.fileSize < 0 || entry.fileSize > 1024 * 1024 * 1024)
				throw 'Update file is too large: $name';
			total += entry.fileSize;
		}
		if (total > 4.0 * 1024 * 1024 * 1024)
			throw "The update ZIP is too large.";

		var base = Path.directory(Sys.programPath());
		var exe = Path.withoutDirectory(Sys.programPath());
		var validExe = ~/^[A-Za-z0-9 _.-]+\.exe$/i;
		if (base == null || base.length == 0 || exe == null || !validExe.match(exe)
			|| base.indexOf("%") >= 0 || base.indexOf("!") >= 0 || base.indexOf("\"") >= 0)
			throw "Unsupported executable path.";
		var stage = Path.join([base, "update-temp"]);
		if (FileSystem.exists(stage))
			throw 'Update staging directory already exists: $stage. Check its contents and remove or rename it before retrying.';
		mkdir(stage);
		var files = Path.join([stage, "files"]);
		mkdir(files);
		var foundExe = false;
		for (entry in entries)
		{
			var name = safeName(entry.fileName);
			if (commonRoot && root != null && name.startsWith(root + "/"))
				name = name.substr(root.length + 1);
			if (name.length == 0 || name.endsWith("/"))
				continue;
			// Player-installed mods and replays are never replaced by an update.
			var lower = name.toLowerCase();
			if (lower.startsWith("mods/") || lower.startsWith("assets/replays/"))
				continue;
			if (lower == "update-temp" || lower.startsWith("update-temp/"))
				throw 'Update contains the reserved staging path: $name';
			if (lower == exe.toLowerCase())
				foundExe = true;
			var output = Path.join([files, name]);
			mkdir(Path.directory(output));
			var content = Reader.unzip(entry);
			if (content.length != entry.fileSize)
				throw 'Invalid ZIP entry size: $name';
			File.saveBytes(output, content);
		}
		if (!foundExe)
			throw 'Update does not contain $exe in its root. Extracted files are in $stage';
		var script = Path.join([stage, "install.bat"]);
		var bat = '@echo off\r\n'
			+ 'cd /d "%~dp0.."\r\n'
			+ ':WAIT\r\n'
			+ 'tasklist /FI "IMAGENAME eq ' + exe + '" 2>NUL | find /I "' + exe + '" >NUL\r\n'
			+ 'if not errorlevel 1 (timeout /t 1 /nobreak >nul & goto WAIT)\r\n'
			+ 'xcopy "%~dp0files\\*" "%cd%\\" /s /e /y /i >nul\r\n'
			+ 'if errorlevel 1 goto ERROR\r\n'
			+ 'goto CLEANUP\r\n'
			+ ':ERROR\r\n'
			+ 'echo Update failed. Update files are in "%~dp0files".\r\n'
			+ 'pause\r\n';
		bat += 'exit /b 1\r\n'
			+ ':CLEANUP\r\n'
			+ 'rmdir /s /q "%~dp0" & if exist "%~dp0" (echo Could not remove update-temp. & pause & exit /b 1) & start "" "%cd%\\' + exe + '" & exit /b 0\r\n';
		File.saveContent(script, bat);
		return script;
	}

	public static function install(script:String):Void
	{
		var process = new sys.io.Process("cmd.exe", ["/c", 'start "" "' + script + '"']);
		var result = process.exitCode();
		process.close();
		if (result != 0)
			throw 'Installer launch failed with exit code $result.';
		Sys.exit(0);
	}
}
#end
