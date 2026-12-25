
package;

import haxe.Json;
import haxe.Http;
import haxe.io.Bytes;
import haxe.io.BytesInput;
import haxe.io.Path;
import haxe.zip.Reader;
import openfl.Lib;

#if sys
import sys.thread.Thread;
import sys.FileSystem;
import sys.io.File;
#end

class UpdaterState extends MusicBeatState
{
    public function new()
    {
        super();
    }

    public static var GITHUB_REPO:String = "RedWindower/FNF-Chud-Engine";
    public static var ASSET_NAME:String = "bin.zip";

    public static var latestVersion:String = "";
    public static var downloadUrl:String = null;
    public static var lastError:String = "";

    public static var busy:Bool = false;

    // Automatically reads the version defined in Project.xml.
    public static function getCurrentVersion():String
    {
        try
        {
            var version = Lib.application.meta.get("version");
            if (version == null || version.length == 0)
                throw "Project.xml does not define an application version.";
            return version;
        }
        catch (e:Dynamic)
        {
            trace("Updater: Could not read Project.xml version: " + e);
            return "0.0.0";
        }
    }

    public static function hasRepo():Bool
    {
        return GITHUB_REPO.length > 0 && GITHUB_REPO.indexOf("/") > 0;
    }

    static function cleanVersion(version:String):String
    {
        version = StringTools.trim(version);

        if (version.length > 0 && version.charAt(0).toLowerCase() == "v")
            version = version.substr(1);

        return version;
    }

    static function compareVersions(a:String, b:String):Int
    {
        a = cleanVersion(a);
        b = cleanVersion(b);

        var first = a.split(".");
        var second = b.split(".");

        var length = first.length > second.length ? first.length : second.length;

        for (i in 0...length)
        {
            var partA = i < first.length ? first[i] : "0";
            var partB = i < second.length ? second[i] : "0";

            partA = partA.split("-")[0].split("+")[0];
            partB = partB.split("-")[0].split("+")[0];

            var numA = Std.parseInt(partA);
            var numB = Std.parseInt(partB);

            if (numA == null) numA = 0;
            if (numB == null) numB = 0;

            if (numA > numB) return 1;
            if (numA < numB) return -1;
        }

        return 0;
    }

    public static function checkForUpdates(?callback:Bool->String->Void, ?onError:String->Void):Void
    {
        if (!hasRepo())
        {
            reportError("Invalid GitHub repository!", onError);
            return;
        }

        #if sys
        Thread.create(function()
        {
            doCheck(callback, onError);
        });
        #else
        doCheck(callback, onError);
        #end
    }

    static function doCheck(?callback:Bool->String->Void, ?onError:String->Void):Void
    {
        try
        {
            var repo = GITHUB_REPO;

            repo = StringTools.replace(repo, "https://github.com/", "");
            repo = StringTools.replace(repo, "http://github.com/", "");

            while (repo.charAt(repo.length - 1) == "/")
                repo = repo.substr(0, repo.length - 1);

            var http = new Http(
                "https://api.github.com/repos/" + repo + "/releases/latest"
            );

            http.setHeader("User-Agent", "FNF-Chud-Engine-Updater");
            http.setHeader("Accept", "application/vnd.github+json");

            http.onData = function(data:String)
            {
                try
                {
                    var json:Dynamic = Json.parse(data);

                    if (json.tag_name == null)
                        throw "GitHub release has no tag_name.";

                    latestVersion = cleanVersion(Std.string(json.tag_name));
                    downloadUrl = null;

                    var assets:Array<Dynamic> = cast json.assets;

                    if (assets != null)
                    {
                        for (asset in assets)
                        {
                            if (asset.name == ASSET_NAME)
                            {
                                downloadUrl = Std.string(asset.browser_download_url);
                                break;
                            }
                        }
                    }

                    var currentVersion = getCurrentVersion();

                    var outdated = compareVersions(latestVersion, currentVersion) > 0;

                    trace("Updater: Current version: " + currentVersion);
                    trace("Updater: Latest version: " + latestVersion);
                    trace("Updater: Update available: " + outdated);

                    if (outdated && downloadUrl == null)
                    {
                        reportError(
                            "Could not find release asset: " + ASSET_NAME,
                            onError
                        );
                        return;
                    }

                    if (callback != null)
                        callback(outdated, latestVersion);
                }
                catch (e:Dynamic)
                {
                    reportError("GitHub response error: " + e, onError);
                }
            };

            http.onError = function(error:String)
            {
                reportError("GitHub HTTP error: " + error, onError);
            };

            http.request(false);
        }
        catch (e:Dynamic)
        {
            reportError("Updater error: " + e, onError);
        }
    }

    static function reportError(message:String, callback:String->Void):Void
    {
        lastError = message;
        trace("Updater: " + message);

        if (callback != null)
            callback(message);
    }

    public static function downloadAndInstall(
        onProgress:Float->Void,
        onStatus:String->Void,
        onError:String->Void
    ):Void
    {
        if (busy)
            return;

        if (downloadUrl == null || downloadUrl.length == 0)
        {
            reportError("No release download URL available!", onError);
            return;
        }

        #if sys
        busy = true;

        Thread.create(function()
        {
            try
            {
                if (onStatus != null)
                    onStatus("Downloading update...");

                var http = new Http(downloadUrl);

                http.setHeader("User-Agent", "FNF-Chud-Engine-Updater");

                http.onBytes = function(bytes:Bytes)
                {
                    try
                    {
                        if (onProgress != null)
                            onProgress(1);

                        if (onStatus != null)
                            onStatus("Extracting update...");

                        installUpdate(bytes);

                        if (onStatus != null)
                            onStatus("Update prepared! Restarting...");

                        busy = false;
                    }
                    catch (e:Dynamic)
                    {
                        busy = false;
                        reportError("Installation failed: " + e, onError);
                    }
                };

                http.onError = function(error:String)
                {
                    busy = false;
                    reportError("Download failed: " + error, onError);
                };

                http.request(false);
            }
            catch (e:Dynamic)
            {
                busy = false;
                reportError("Download error: " + e, onError);
            }
        });
        #else
        reportError("Automatic updating is only supported on desktop.", onError);
        #end
    }

    #if sys

    static function ensureDirectory(path:String):Void
    {
        if (path == null || path.length == 0 || FileSystem.exists(path))
            return;

        var parent = Path.directory(path);

        if (parent != path && parent.length > 0 && !FileSystem.exists(parent))
            ensureDirectory(parent);

        if (!FileSystem.exists(path))
            FileSystem.createDirectory(path);
    }

    static function deleteRecursive(path:String):Void
    {
        if (!FileSystem.exists(path))
            return;

        if (FileSystem.isDirectory(path))
        {
            for (file in FileSystem.readDirectory(path))
                deleteRecursive(Path.join([path, file]));

            FileSystem.deleteDirectory(path);
        }
        else
        {
            FileSystem.deleteFile(path);
        }
    }

    static function safeZipPath(name:String):String
    {
        name = StringTools.replace(name, "\\", "/");

        if (name.length == 0 || name.charAt(0) == "/" || name.indexOf(":") >= 0)
            throw "Unsafe ZIP path: " + name;

        for (part in name.split("/"))
        {
            if (part == "..")
                throw "Unsafe ZIP path: " + name;
        }

        return name;
    }

    static function installUpdate(bytes:Bytes):Void
    {
        var entries = Reader.readZip(new BytesInput(bytes));

        if (entries == null || entries.length == 0)
            throw "Downloaded ZIP is empty!";

        var baseDir = Path.directory(Sys.programPath());

        if (baseDir == null || baseDir.length == 0)
            baseDir = Sys.getCwd();

        var rootDir:String = null;
        var hasCommonRoot:Bool = true;

        // Detect whether the ZIP contains one enclosing folder.
        for (entry in entries)
        {
            var name = safeZipPath(entry.fileName);

            if (name.length == 0 || StringTools.endsWith(name, "/"))
                continue;

            var slash = name.indexOf("/");

            if (slash < 0)
            {
                hasCommonRoot = false;
                break;
            }

            var root = name.substr(0, slash);

            if (rootDir == null)
                rootDir = root;
            else if (root != rootDir)
            {
                hasCommonRoot = false;
                break;
            }
        }

        if (rootDir == null)
            hasCommonRoot = false;

        var tempDir = Path.join([baseDir, "update_temp"]);

        deleteRecursive(tempDir);
        ensureDirectory(tempDir);

        // Extract update files.
        for (entry in entries)
        {
            var name = safeZipPath(entry.fileName);

            if (hasCommonRoot)
            {
                if (name == rootDir)
                    continue;

                if (StringTools.startsWith(name, rootDir + "/"))
                    name = name.substr(rootDir.length + 1);
            }

            if (name.length == 0 || StringTools.endsWith(name, "/"))
                continue;

            var output = Path.join([tempDir, name]);

            ensureDirectory(Path.directory(output));

            File.saveBytes(output, Reader.unzip(entry));
        }

        var exeName = Path.withoutDirectory(Sys.programPath());

        if (exeName == null || exeName.length == 0)
            throw "Could not determine executable name!";

        var batPath = Path.join([baseDir, "update.bat"]);

        var bat = "@echo off\r\n"
            + "title the cool updater :D\r\n"
            + "cd /d \"%~dp0\"\r\n"
            + "echo Waiting for FNF Chud Engine to close...\r\n"
            + ":WAIT\r\n"
            + "tasklist /FI \"IMAGENAME eq " + exeName + "\" 2>NUL | find /I \"" + exeName + "\" >NUL\r\n"
            + "if not errorlevel 1 (\r\n"
            + "    timeout /t 1 /nobreak >nul\r\n"
            + "    goto WAIT\r\n"
            + ")\r\n"
            + "echo Installing update...\r\n"
            + "xcopy \"%~dp0update_temp\\*\" \"%~dp0\" /s /e /y /i >nul\r\n"
            + "if errorlevel 1 goto ERROR\r\n"
            + "rmdir /s /q \"%~dp0update_temp\"\r\n"
            + "echo Update complete!\r\n"
            + "start \"\" \"%~dp0" + exeName + "\"\r\n"
            + "del \"%~f0\"\r\n"
            + "exit /b\r\n"
            + ":ERROR\r\n"
            + "echo Update failed! Files remain in update_temp.\r\n"
            + "pause\r\n";

        File.saveContent(batPath, bat);

        trace("Updater: Launching installer...");

        new sys.io.Process("cmd", [
            "/c",
            "start",
            "",
            "/min",
            batPath
        ]);

        Sys.exit(0);
    }

    #end
}
