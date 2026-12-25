
package;

import UpdaterState;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;

class OutdatedSubState extends MusicBeatState
{
    public static var leftState:Bool = false;

    private var bgColors:Array<String> = [
        '#314d7f',
        '#4e7093',
        '#70526e',
        '#594465'
    ];

    private var colorRotation:Int = 1;
    private var message:FlxText;
    private var progressText:FlxText;
    private var progressBg:FlxSprite;
    private var progressBar:FlxSprite;
    private var updating:Bool = false;
    private var leaving:Bool = false;

    override function create()
    {
        super.create();

        var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('week54prototype', 'shared'));
        bg.scale.set(1.55, 1.55);
        bg.screenCenter();
        bg.antialiasing = FlxG.save.data.antialiasing;
        add(bg);

        var logo:FlxSprite = new FlxSprite(FlxG.width, 0).loadGraphic(Paths.image('KadeEngineLogo'));
        logo.scale.set(0.3, 0.3);
        logo.x -= logo.frameHeight;
        logo.y -= 180;
        logo.alpha = 0.8;
        logo.antialiasing = FlxG.save.data.antialiasing;
        add(logo);

        message = new FlxText(0, 0, FlxG.width,
            "YOUR CHUD ENGINE IS OUTDATED!\n"
            + "Current version: " + UpdaterState.getCurrentVersion()
            + "\nLatest version: " + UpdaterState.latestVersion
            + "\n\nPress ENTER to download and install the update."
            + "\nPress G to open the GitHub release page."
            + "\nPress ESCAPE to continue without updating.",
            28);

        message.setFormat("VCR OSD Mono", 28, FlxColor.fromRGB(200, 200, 200), CENTER);
        message.borderColor = FlxColor.BLACK;
        message.borderSize = 3;
        message.borderStyle = FlxTextBorderStyle.OUTLINE;
        message.screenCenter();
        add(message);

        progressBg = new FlxSprite(0, FlxG.height - 125).makeGraphic(600, 24, FlxColor.BLACK);
        progressBg.screenCenter(X);
        progressBg.visible = false;
        add(progressBg);

        progressBar = new FlxSprite(progressBg.x + 2, progressBg.y + 2).makeGraphic(1, 20, FlxColor.LIME);
        progressBar.scale.x = 0;
        progressBar.visible = false;
        add(progressBar);

        progressText = new FlxText(0, progressBg.y - 35, FlxG.width, "", 20);
        progressText.setFormat("VCR OSD Mono", 20, FlxColor.WHITE, CENTER);
        add(progressText);

        FlxTween.color(bg, 2, bg.color, FlxColor.fromString(bgColors[colorRotation]));

        FlxTween.angle(logo, logo.angle, -10, 2, {
            ease: FlxEase.quartInOut
        });

        new FlxTimer().start(2, function(tmr:FlxTimer)
        {
            FlxTween.color(bg, 2, bg.color, FlxColor.fromString(bgColors[colorRotation]));

            if (colorRotation < bgColors.length - 1)
                colorRotation++;
            else
                colorRotation = 0;
        }, 0);

        new FlxTimer().start(2, function(tmr:FlxTimer)
        {
            if (logo.angle == -10)
                FlxTween.angle(logo, logo.angle, 10, 2, {ease: FlxEase.quartInOut});
            else
                FlxTween.angle(logo, logo.angle, -10, 2, {ease: FlxEase.quartInOut});
        }, 0);

        new FlxTimer().start(0.8, function(tmr:FlxTimer)
        {
            FlxTween.tween(logo, {alpha: logo.alpha == 0.8 ? 1 : 0.8}, 0.8, {
                ease: FlxEase.quartInOut
            });
        }, 0);
    }

    function startUpdate():Void
    {
        if (updating || leaving)
            return;

        if (UpdaterState.downloadUrl == null || UpdaterState.downloadUrl.length == 0)
        {
            progressText.text = "No download URL found for this release.";
            progressText.color = FlxColor.RED;
            return;
        }

        updating = true;

        message.text = "INSTALLING CHUD ENGINE UPDATE...";
        progressBg.visible = true;
        progressBar.visible = true;
        progressText.text = "Starting download...";
        progressText.color = FlxColor.WHITE;

        UpdaterState.downloadAndInstall(
            function(progress:Float)
            {
                progressBar.scale.x = 596 * progress;
                progressText.text = "Downloading: " + Std.int(progress * 100) + "%";
            },
            function(status:String)
            {
                progressText.text = status;
            },
            function(error:String)
            {
                updating = false;
                progressText.text = "UPDATE FAILED: " + error;
                progressText.color = FlxColor.RED;
                message.text = "The update failed.\nPress ESCAPE to return to the main menu.";
            }
        );
    }

    function leaveState():Void
    {
        if (leaving || updating)
            return;

        leaving = true;
        leftState = true;

        FlxG.switchState(new MainMenuState());
    }

    override function update(elapsed:Float)
    {
        if (!updating && !leaving)
        {
            if (controls.ACCEPT)
            {
                startUpdate();
            }
            else if (FlxG.keys.justPressed.G)
            {
                FlxG.openURL("https://github.com/" + UpdaterState.GITHUB_REPO + "/releases");
            }
            else if (controls.BACK)
            {
                leaveState();
            }
        }

        super.update(elapsed);
    }
}
