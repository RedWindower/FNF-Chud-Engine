
package;

#if sys
import smTools.SMFile;
#end
import UpdaterState;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.addons.display.FlxGridOverlay;
import flixel.addons.transition.FlxTransitionSprite.GraphicTransTileDiamond;
import flixel.addons.transition.FlxTransitionableState;
import flixel.addons.transition.TransitionData;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.group.FlxGroup;
import flixel.input.gamepad.FlxGamepad;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.system.FlxSound;
import flixel.system.ui.FlxSoundTray;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import io.newgrounds.NG;
import lime.app.Application;
import openfl.Assets;

#if windows
import Discord.DiscordClient;
#end

#if cpp
import sys.thread.Thread;
#end

using StringTools;

class TitleState extends MusicBeatState
{
    static var initialized:Bool = false;

    public static var updateCheckComplete:Bool = false;
    public static var mustUpdate:Bool = false;

    var enterPending:Bool = false;

    var blackScreen:FlxSprite;
    var credGroup:FlxGroup;
    var credTextShit:Alphabet;
    var textGroup:FlxGroup;
    var ngSpr:FlxSprite;

    var curWacky:Array<String> = [];
    var wackyImage:FlxSprite;

    override public function create():Void
    {
        #if sys
        if (!sys.FileSystem.exists(Sys.getCwd() + "/assets/replays"))
            sys.FileSystem.createDirectory(Sys.getCwd() + "/assets/replays");
        #end

        @:privateAccess
        {
            trace("Loaded " + openfl.Assets.getLibrary("default").assetsLoaded + " assets (DEFAULT)");
        }

        FlxG.save.bind('funkin', 'ninjamuffin99');

        PlayerSettings.init();
        KadeEngineData.initSave();
        Highscore.load();

        // Check GitHub for an update.
        updateCheckComplete = false;
        mustUpdate = false;

        UpdaterState.checkForUpdates(
            function(outdated:Bool, version:String)
            {
                mustUpdate = outdated;
                updateCheckComplete = true;

                trace("UpdaterState: latest version is " + version);
                trace("UpdaterState: update available: " + outdated);
            },
            function(error:String)
            {
                trace("UpdaterState: update check failed: " + error);
                mustUpdate = false;
                updateCheckComplete = true;
            }
        );

        curWacky = FlxG.random.getObject(getIntroTextShit());

        trace('hello');

        super.create();

        #if ng
        var ng:NGio = new NGio(APIStuff.API, APIStuff.EncKey);
        trace('NEWGROUNDS LOL');
        #end

        #if FREEPLAY
        FlxG.switchState(new FreeplayState());
        #elseif CHARTING
        FlxG.switchState(new ChartingState());
        #else
            #if !cpp
            new FlxTimer().start(1, function(tmr:FlxTimer)
            {
                startIntro();
            });
            #else
            startIntro();
            #end
        #end
    }

    var logoBl:FlxSprite;
    var gfDance:FlxSprite;
    var danceLeft:Bool = false;
    var titleText:FlxSprite;
    var transitionBlack:FlxSprite;

    function startIntro()
    {
        persistentUpdate = true;

        var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
        add(bg);

        if (Main.watermarks)
        {
            logoBl = new FlxSprite(-150, 1500);
            logoBl.frames = Paths.getSparrowAtlas('chudEngineLogo');
        }
        else
        {
            logoBl = new FlxSprite(-150, -100);
            logoBl.frames = Paths.getSparrowAtlas('logoBumpin');
        }

        logoBl.antialiasing = FlxG.save.data.antialiasing;
        logoBl.animation.addByPrefix('bump', 'logo bumpin', 24, false);
        logoBl.updateHitbox();

        gfDance = new FlxSprite(FlxG.width * 0.4, FlxG.height * 0.07);
        gfDance.frames = Paths.getSparrowAtlas('gfDanceTitle');
        gfDance.animation.addByIndices('danceLeft', 'gfDance', [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14], "", 24, false);
        gfDance.animation.addByIndices('danceRight', 'gfDance', [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29], "", 24, false);
        gfDance.antialiasing = FlxG.save.data.antialiasing;
        add(gfDance);
        add(logoBl);

        titleText = new FlxSprite(100, FlxG.height * 0.8);
        titleText.frames = Paths.getSparrowAtlas('titleEnter');
        titleText.animation.addByPrefix('idle', "Press Enter to Begin", 24);
        titleText.animation.addByPrefix('press', "ENTER PRESSED", 24);
        titleText.antialiasing = FlxG.save.data.antialiasing;
        titleText.animation.play('idle');
        titleText.updateHitbox();
        add(titleText);

        var logo:FlxSprite = new FlxSprite().loadGraphic(Paths.image('logo'));
        logo.screenCenter();
        logo.antialiasing = FlxG.save.data.antialiasing;

        credGroup = new FlxGroup();
        add(credGroup);
        textGroup = new FlxGroup();

        blackScreen = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
        credGroup.add(blackScreen);

        credTextShit = new Alphabet(0, 0, "ninjamuffin99\nPhantomArcade\nkawaisprite\nevilsk8er", true);
        credTextShit.screenCenter();
        credTextShit.visible = false;

        ngSpr = new FlxSprite(0, FlxG.height * 0.52).loadGraphic(Paths.image('newgrounds_logo'));
        add(ngSpr);
        ngSpr.visible = false;
        ngSpr.setGraphicSize(Std.int(ngSpr.width * 0.8));
        ngSpr.updateHitbox();
        ngSpr.screenCenter(X);
        ngSpr.antialiasing = FlxG.save.data.antialiasing;

        FlxTween.tween(credTextShit, {y: credTextShit.y + 20}, 2.9, {
            ease: FlxEase.quadInOut,
            type: PINGPONG
        });

        FlxG.mouse.visible = false;

        if (initialized)
            skipIntro();
        else
        {
            var diamond:FlxGraphic = FlxGraphic.fromClass(GraphicTransTileDiamond);
            diamond.persist = true;
            diamond.destroyOnNoUse = false;

            FlxTransitionableState.defaultTransIn = new TransitionData(
                FADE,
                FlxColor.BLACK,
                1,
                new FlxPoint(0, -1),
                {asset: diamond, width: 32, height: 32},
                new FlxRect(-200, -200, FlxG.width * 1.4, FlxG.height * 1.4)
            );

            FlxTransitionableState.defaultTransOut = new TransitionData(
                FADE,
                FlxColor.BLACK,
                0.7,
                new FlxPoint(0, 1),
                {asset: diamond, width: 32, height: 32},
                new FlxRect(-200, -200, FlxG.width * 1.4, FlxG.height * 1.4)
            );

            transIn = FlxTransitionableState.defaultTransIn;
            transOut = FlxTransitionableState.defaultTransOut;

            FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
            FlxG.sound.music.fadeIn(4, 0, 0.7);
            Conductor.changeBPM(102);
            initialized = true;
        }
    }

    function getIntroTextShit():Array<Array<String>>
    {
        var fullText:String = Assets.getText(Paths.txt('data/introText'));
        var firstArray:Array<String> = fullText.split('\n');
        var swagGoodArray:Array<Array<String>> = [];

        for (i in firstArray)
            swagGoodArray.push(i.split('--'));

        return swagGoodArray;
    }

    var transitioning:Bool = false;

    function beginTitleTransition():Void
    {
        if (transitioning)
            return;

        transitioning = true;

        #if !switch
        NGio.unlockMedal(60960);

        if (Date.now().getDay() == 5)
            NGio.unlockMedal(61034);
        #end

        if (FlxG.save.data.flashing)
            titleText.animation.play('press');

        FlxG.sound.play(Paths.sound('confirmMenu'), 0.7);

        MainMenuState.firstStart = true;
        MainMenuState.finishedFunnyMove = false;

        FlxTween.tween(gfDance, {alpha: 0}, 0.65, {
            ease: FlxEase.quadOut
        });

        FlxTween.tween(titleText, {alpha: 0}, 0.65, {
            ease: FlxEase.quadOut
        });

        FlxTween.tween(logoBl, {
            x: (FlxG.width - logoBl.width) * 0.5,
            y: (FlxG.height - logoBl.height) * 0.5,
            angle: 0
        }, 1.35, {
            ease: FlxEase.quartInOut
        });

        FlxTween.tween(FlxG.camera, {zoom: 1.35}, 1.65, {
            ease: FlxEase.quadIn
        });

        transitionBlack = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
        transitionBlack.scrollFactor.set();
        transitionBlack.alpha = 0;
        transitionBlack.cameras = [FlxG.camera];
        add(transitionBlack);

        FlxTween.tween(transitionBlack, {alpha: 1}, 1.5, {
            ease: FlxEase.quadIn
        });

        new FlxTimer().start(1.7, function(tmr:FlxTimer)
        {
            if (mustUpdate)
                FlxG.switchState(new OutdatedSubState());
            else
                FlxG.switchState(new MainMenuState());
        });
    }

    override function update(elapsed:Float)
    {
        if (FlxG.sound.music != null)
            Conductor.songPosition = FlxG.sound.music.time;

        if (FlxG.keys.justPressed.F)
            FlxG.fullscreen = !FlxG.fullscreen;

        var pressedEnter:Bool = controls.ACCEPT;

        #if mobile
        for (touch in FlxG.touches.list)
        {
            if (touch.justPressed)
                pressedEnter = true;
        }
        #end

        if (pressedEnter && !transitioning && skippedIntro)
            enterPending = true;

        // If ENTER was pressed before GitHub responds, wait for the check.
        if (enterPending && updateCheckComplete && !transitioning)
            beginTitleTransition();

        if (pressedEnter && !skippedIntro && initialized)
            skipIntro();

        super.update(elapsed);
    }

    function createCoolText(textArray:Array<String>)
    {
        for (i in 0...textArray.length)
        {
            var money:Alphabet = new Alphabet(0, 0, textArray[i], true, false);
            money.screenCenter(X);
            money.y += (i * 60) + 200;
            credGroup.add(money);
            textGroup.add(money);
        }
    }

    function addMoreText(text:String)
    {
        var coolText:Alphabet = new Alphabet(0, 0, text, true, false);
        coolText.screenCenter(X);
        coolText.y += (textGroup.length * 60) + 200;
        credGroup.add(coolText);
        textGroup.add(coolText);
    }

    function deleteCoolText()
    {
        while (textGroup.members.length > 0)
        {
            credGroup.remove(textGroup.members[0], true);
            textGroup.remove(textGroup.members[0], true);
        }
    }

    override function beatHit()
    {
        super.beatHit();

        logoBl.animation.play('bump', true);
        danceLeft = !danceLeft;

        if (danceLeft)
            gfDance.animation.play('danceRight');
        else
            gfDance.animation.play('danceLeft');

        FlxG.log.add(curBeat);

        switch (curBeat)
        {
            case 0:
                deleteCoolText();
            case 1:
                createCoolText(['ninjamuffin99', 'phantomArcade', 'kawaisprite', 'evilsk8er']);
            case 3:
                addMoreText('present');
            case 4:
                deleteCoolText();
            case 5:
                if (Main.watermarks)
                    createCoolText(['Chud Engine', 'by']);
                else
                    createCoolText(['In Partnership', 'with']);
            case 7:
                if (Main.watermarks)
                    addMoreText('RedWindows');
                else
                {
                    addMoreText('Newgrounds');
                    ngSpr.visible = true;
                }
            case 8:
                deleteCoolText();
                ngSpr.visible = false;
            case 9:
                createCoolText([curWacky[0]]);
            case 11:
                addMoreText(curWacky[1]);
            case 12:
                deleteCoolText();
            case 13:
                addMoreText('Friday');
            case 14:
                addMoreText('Night');
            case 15:
                addMoreText('Funkin');
            case 16:
                skipIntro();
        }
    }

    var skippedIntro:Bool = false;

    function skipIntro():Void
    {
        if (!skippedIntro)
        {
            remove(ngSpr);

            FlxG.camera.flash(FlxColor.WHITE, 4);
            remove(credGroup);

            FlxTween.tween(logoBl, {y: -100}, 1.4, {
                ease: FlxEase.expoInOut
            });

            logoBl.angle = -4;

            new FlxTimer().start(0.01, function(tmr:FlxTimer)
            {
                if (logoBl.angle == -4)
                    FlxTween.angle(logoBl, logoBl.angle, 4, 4, {
                        ease: FlxEase.quartInOut
                    });

                if (logoBl.angle == 4)
                    FlxTween.angle(logoBl, logoBl.angle, -4, 4, {
                        ease: FlxEase.quartInOut
                    });
            }, 0);

            skippedIntro = true;
        }
    }
}
