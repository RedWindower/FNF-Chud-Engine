package;

#if windows
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.ui.FlxInputText;
import flixel.text.FlxText;
import flixel.ui.FlxButton;
import flixel.util.FlxColor;
import haxe.Json;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
import sys.thread.Deque;
import sys.thread.Thread;
using StringTools;

class ModBrowserState extends MusicBeatState
{
	static inline var API = "https://gamebanana.com/apiv11/";
	static inline var PAGE_SIZE = 8;
	static inline var MAX_DOWNLOAD = 512 * 1024 * 1024;
	var query:FlxInputText;
	var status:FlxText;
	var heading:FlxText;
	var rows:Array<FlxButton> = [];
	var rowTexts:Array<FlxText> = [];
	var rowCards:Array<FlxSprite> = [];
	var records:Array<Dynamic> = [];
	var files:Array<Dynamic> = [];
	var showingFiles:Bool = false;
	var page:Int = 1;
	var filePage:Int = 0;
	var recordPage:Int = 0;
	var previousLastPage:Bool = false;
	var activeQuery:String = "";
	var requestId:Int = 0;
	var replies:Deque<Dynamic> = new Deque<Dynamic>();
	var busy:Bool = false;
	var downloading:Bool = false;
	var disposed:Bool = false;
	var previousMouseVisible:Bool;
	var returnToOnline:Bool;
	var selectedRow:Int = 0;
	var basicInstall:Bool = false;
	var installButton:FlxButton;

	public function new(returnToOnline:Bool = false)
	{
		super();
		this.returnToOnline = returnToOnline;
	}

	override function create():Void
	{
		super.create();
		previousMouseVisible = FlxG.mouse.visible;
		FlxG.mouse.visible = true;
		OnlineMenuStyle.background(this);
		OnlineMenuStyle.panel(this, 25, 60, FlxG.width - 50, 65);
		OnlineMenuStyle.panel(this, 25, 570, FlxG.width - 50, 110);
		heading = new FlxText(40, 20, FlxG.width - 80, "GAMEBANANA MOD BROWSER", 28);
		heading.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, CENTER);
		add(heading);
		add(new FlxText(40, 65, FlxG.width - 80, "Search FNF mods, or paste a GameBanana mod URL:", 16));
		query = new FlxInputText(40, 90, 650, "", 18);
		add(query);
		add(new FlxButton(710, 90, "Search", search));
		add(new FlxButton(810, 90, "Latest", function()
		{
			if (busy || downloading)
				return;
			activeQuery = "";
			query.text = "";
			page = 1;
			previousLastPage = false;
			loadPage();
		}));
		add(new FlxButton(910, 90, "Back", function()
		{
			if (downloading)
			{
				status.text = "Wait for the download to finish before leaving.";
				return;
			}
			goBack();
		}));
		for (i in 0...PAGE_SIZE)
		{
			var index = i;
			rowCards.push(OnlineMenuStyle.panel(this, 25, 135 + i * 48, FlxG.width - 50, 43));
			var button = new FlxButton(40, 145 + i * 48, "View", function() choose(index));
			add(button);
			rows.push(button);
			var text = new FlxText(140, 145 + i * 48, FlxG.width - 180, "", 18);
			text.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			add(text);
			rowTexts.push(text);
		}
		add(new FlxButton(40, 535, "Previous", function() changePage(-1)));
		add(new FlxButton(150, 535, "Next", function() changePage(1)));
		installButton = new FlxButton(260, 535, "ZIP only", function()
		{
			if (busy || downloading)
				return;
			basicInstall = !basicInstall;
			installButton.label.text = basicInstall ? "Basic install" : "ZIP only";
			status.text = basicInstall
				? "Basic install enabled: songs, characters and static stages only. Lua, events and shaders will NOT run."
				: "Downloads will be saved without installation.";
		});
		add(installButton);
		add(new FlxButton(380, 535, "Play mod", function()
		{
			if (busy || downloading)
				return;
			if (ModAssets.directory == null)
				status.text = "Enable Basic install, then select a ZIP file first.";
			else
				FlxG.switchState(new FreeplayState());
		}));
		add(new FlxButton(500, 535, "Disable mod", function()
		{
			if (busy || downloading)
				return;
			ModAssets.clear();
			FlxG.save.data.activeModDirectory = null;
			FlxG.save.flush();
			status.text = "Mod disabled. Installed files have been kept.";
		}));
		status = new FlxText(40, 580, FlxG.width - 80, "", 16);
		status.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(status);
		var help = new FlxText(40, 650, FlxG.width - 80, "UP/DOWN: SELECT   ENTER: OPEN   Q/E: PAGE   ESC: BACK", 14);
		help.color = 0xffb3c6dc;
		add(help);
		loadPage();
	}

	function search():Void
	{
		if (busy || downloading)
			return;
		var value = query.text.trim();
		var modUrl = ~/^https:\/\/(?:www\.)?gamebanana\.com\/mods\/([0-9]+)\/?(?:\?.*)?$/i;
		if (modUrl.match(value))
		{
			loadFiles(Std.parseInt(modUrl.matched(1)));
			return;
		}
		var gameJoltUrl = ~/^https:\/\/(?:www\.)?gamejolt\.com\/games\/[A-Za-z0-9_-]+\/[0-9]+(?:[\/?#].*)?$/i;
		if (gameJoltUrl.match(value))
		{
			FlxG.openURL(value);
			status.text = "Game Jolt opened in your browser; in-app file listing is not supported.";
			return;
		}
		if (value.indexOf("://") >= 0)
		{
			status.text = "Paste a GameBanana mod-page URL, or enter search words.";
			return;
		}
		activeQuery = value;
		page = 1;
		recordPage = 0;
		previousLastPage = false;
		loadPage();
	}

	function loadPage():Void
	{
		showingFiles = false;
		heading.text = "GAMEBANANA MOD BROWSER";
		var url = activeQuery.length == 0
			? API + "Mod/Index?_nPage=" + page + "&_nPerpage=" + PAGE_SIZE + "&_aFilters%5BGeneric_Game%5D=8694"
			: API + "Util/Search/Results?_nPage=" + page + "&_sModelName=Mod&_idGameRow=8694&_sSearchString=" + StringTools.urlEncode(activeQuery);
		request(url, "list");
	}

	function loadFiles(id:Int):Void
	{
		if (id <= 0)
		{
			status.text = "Invalid mod ID.";
			return;
		}
		request(API + "Mod/" + id + "?_csvProperties=_sName,_aFiles,_sProfileUrl", "files");
	}

	function request(url:String, kind:String):Void
	{
		if (busy || downloading)
			return;
		busy = true;
		var id = ++requestId;
		status.text = "Loading GameBanana...";
		Thread.create(function()
		{
			try
			{
				var http = new haxe.Http(url);
				http.setHeader("User-Agent", "Chud-Engine-Mod-Browser");
				http.onData = function(data:String)
				{
					try replies.add({id: id, kind: kind, data: Json.parse(data)})
					catch (e:Dynamic) replies.add({id: id, error: "Invalid GameBanana response: " + Std.string(e)});
				};
				http.onError = function(error:String) replies.add({id: id, error: error});
				http.request(false);
			}
			catch (e:Dynamic)
				replies.add({id: id, error: Std.string(e)});
		});
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (query.hasFocus && FlxG.keys.justPressed.ENTER && !busy && !downloading)
		{
			query.hasFocus = false;
			search();
			return;
		}
		if (!query.hasFocus && !busy && !downloading)
		{
			if (controls.BACK)
			{
				goBack();
				return;
			}
			if (FlxG.keys.justPressed.Q)
				changePage(-1);
			else if (FlxG.keys.justPressed.E)
				changePage(1);
			else if (controls.UP_P || controls.DOWN_P)
			{
				var visible = 0;
				for (button in rows)
					if (button.visible)
						visible++;
				if (visible > 0)
				{
					selectedRow = (selectedRow + (controls.UP_P ? -1 : 1) + visible) % visible;
					updateRows();
				}
			}
			else if (controls.ACCEPT && rows[selectedRow].visible)
				choose(selectedRow);
		}
		var reply = replies.pop(false);
		while (reply != null)
		{
			if (reply.id == requestId)
			{
				busy = false;
				if (reply.error != null)
					status.text = "GameBanana request failed: " + Std.string(reply.error);
				else if (reply.data == null)
					status.text = "GameBanana returned an empty response.";
				else if (reply.kind == "list")
				{
					if (!Std.isOfType(reply.data._aRecords, Array))
						status.text = "GameBanana returned an invalid mod list.";
					else
					{
						records = cast reply.data._aRecords;
						recordPage = previousLastPage ? Std.int(Math.max(0, Math.ceil(records.length / PAGE_SIZE) - 1)) : 0;
						previousLastPage = false;
						updateRows();
						status.text = "Page " + page + ". Select a mod to view its files.";
					}
				}
				else
				{
					if (!Std.isOfType(reply.data._aFiles, Array) || !Std.isOfType(reply.data._sName, String))
						status.text = "This mod has no available file listing.";
					else
					{
						showingFiles = true;
						files = cast reply.data._aFiles;
						filePage = 0;
						heading.text = reply.data._sName;
						updateRows();
						status.text = "Select a file. Enable Basic install to convert supported Psych ZIP content (no Lua/events/shaders).";
					}
				}
			}
			reply = replies.pop(false);
		}
	}

	function goBack():Void
	{
		if (busy || downloading)
		{
			status.text = "Wait for the current request to finish.";
			return;
		}
		if (showingFiles)
			loadPage();
		else if (returnToOnline)
			FlxG.switchState(new OnlineState());
		else
			FlxG.switchState(new MainMenuState());
	}

	function updateRows():Void
	{
		var first = (showingFiles ? filePage : recordPage) * PAGE_SIZE;
		var count = showingFiles ? files.length : records.length;
		if (selectedRow < 0 || selectedRow >= rows.length || first + selectedRow >= count)
			selectedRow = 0;
		for (i in 0...rows.length)
		{
			var index = (showingFiles ? filePage : recordPage) * PAGE_SIZE + i;
			var items = showingFiles ? files : records;
			rows[i].visible = index < items.length;
			rows[i].active = rows[i].visible;
			rowTexts[i].visible = rows[i].visible;
			rowCards[i].visible = rows[i].visible;
			rowCards[i].alpha = i == selectedRow ? 1 : 0.5;
			rowTexts[i].color = i == selectedRow ? 0xff55d8ef : FlxColor.WHITE;
			if (rows[i].visible)
			{
				var item = items[index];
				var name = showingFiles ? item._sFile : item._sName;
				rows[i].label.text = showingFiles ? "Download" : "View";
				var label = Std.isOfType(name, String) ? name : "(unnamed)";
				if (showingFiles && (Std.isOfType(item._nFilesize, Int) || Std.isOfType(item._nFilesize, Float)))
					label += " (" + Math.round(item._nFilesize / 1048576 * 10) / 10 + " MiB)";
				if (showingFiles && Std.isOfType(item._sDescription, String) && item._sDescription.length > 0)
					label += " - " + item._sDescription;
				rowTexts[i].text = (i == selectedRow ? "> " : "  ") + label;
			}
		}
	}

	function choose(index:Int):Void
	{
		if (busy || downloading)
			return;
		if (showingFiles)
		{
			var at = filePage * PAGE_SIZE + index;
			if (at < files.length)
				download(files[at]);
		}
		else
		{
			var at = recordPage * PAGE_SIZE + index;
			if (at < records.length && Std.isOfType(records[at]._idRow, Int))
				loadFiles(records[at]._idRow);
		}
	}

	function changePage(delta:Int):Void
	{
		if (busy || downloading)
			return;
		if (showingFiles)
		{
			var next = filePage + delta;
			if (next >= 0 && next * PAGE_SIZE < files.length)
			{
				filePage = next;
				updateRows();
			}
		}
		else if (delta > 0 && (recordPage + 1) * PAGE_SIZE < records.length)
		{
			recordPage++;
			updateRows();
		}
		else if (delta < 0 && recordPage > 0)
		{
			recordPage--;
			updateRows();
		}
		else if (page + delta > 0)
		{
			if (delta > 0 && records.length == 0)
				return;
			page += delta;
			previousLastPage = delta < 0;
			loadPage();
		}
	}

	function download(file:Dynamic):Void
	{
		if (!Std.isOfType(file._idRow, Int) || file._idRow <= 0 || !Std.isOfType(file._sFile, String)
			|| (!Std.isOfType(file._nFilesize, Int) && !Std.isOfType(file._nFilesize, Float))
			|| file._nFilesize <= 0 || file._nFilesize > MAX_DOWNLOAD)
		{
			status.text = "Invalid file or file exceeds the 512 MiB download limit.";
			return;
		}
		var safe = ~/[^A-Za-z0-9._-]/g;
		var name = safe.replace(file._sFile, "_");
		if (name.length > 100)
			name = name.substr(name.length - 100);
		var base = Path.directory(Sys.programPath());
		var dir = Path.join([base, "mods", "downloads"]);
		var output = Path.join([dir, Std.string(file._idRow) + "-" + name]);
		try
		{
			if (FileSystem.exists(output))
			{
				if (basicInstall)
				{
					installMod(output, file._idRow);
					return;
				}
				throw "Already downloaded. Enable Basic install and select it again to install.";
			}
			var modDir = Path.join([base, "mods"]);
			if (!FileSystem.exists(modDir))
				FileSystem.createDirectory(modDir);
			if (!FileSystem.exists(dir))
				FileSystem.createDirectory(dir);
		}
		catch (e:Dynamic)
		{
			status.text = "Download/install failed: " + Std.string(e);
			return;
		}
		downloading = true;
		status.text = "Downloading... Mod compatibility is not guaranteed.";
		var request = new lime.net.HTTPRequest<lime.utils.Bytes>("https://gamebanana.com/dl/" + file._idRow);
		request.followRedirects = true;
		var future = request.load();
		future.onProgress(function(loaded:Int, total:Int)
		{
			if (!disposed && total > 0)
				status.text = "Downloading: " + Math.floor(loaded / total * 100) + "%";
		});
		future.onError(function(error:Dynamic)
		{
			downloading = false;
			if (!disposed)
				status.text = "Download failed: " + Std.string(error);
		});
		future.onComplete(function(bytes:lime.utils.Bytes)
		{
			downloading = false;
			try
			{
				if (bytes.length > MAX_DOWNLOAD || bytes.length != file._nFilesize)
					throw "Downloaded size does not match the GameBanana listing.";
				if (FileSystem.exists(output))
					throw "The destination already exists.";
				File.saveBytes(output, haxe.io.Bytes.ofData(bytes.getData()));
				if (basicInstall)
					installMod(output, file._idRow);
				else if (!disposed)
					status.text = "Saved to mods/downloads. This file is NOT installed or converted.";
			}
			catch (e:Dynamic)
			{
				if (!disposed)
					status.text = "Download/install failed: " + Std.string(e);
			}
		});
	}

	function installMod(archive:String, id:Int):Void
	{
		if (!archive.toLowerCase().endsWith(".zip"))
			throw "Basic installation supports ZIP archives only.";
		var bytes = File.getBytes(archive);
		if (bytes.length > MAX_DOWNLOAD)
			throw "Mod ZIP exceeds the download size limit.";
		var destination = ModInstaller.install(bytes, id);
		ModAssets.activate(destination);
		FlxG.save.data.activeModDirectory = destination;
		FlxG.save.flush();
		status.text = "Basic mod installed and enabled. Select Play mod.\nLua scripts, events, shaders, videos and custom UI are disabled.\nFull compatibility warning: mods/installed/" + id + "-v2/chud-mod.json";
	}

	override function destroy():Void
	{
		disposed = true;
		FlxG.mouse.visible = previousMouseVisible;
		super.destroy();
	}
}
#end
