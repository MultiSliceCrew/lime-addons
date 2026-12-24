package lime.addons.macro;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import sys.FileSystem;

class Setup
{
	public static var cachePath(default, null):String = null;
	public static var profile(default, null):String = "balanced";

	static var jumbo:Null<String> = null;

	public static function init():Void
	{
		if (Context.defined("display") || !Context.defined("cpp")) return;

		setupCache();
		setupProfile();
		setupJumbo();
		setupRelease();
		setupReport();
	}

	static function setupReport():Void
	{
		if (!has("lime_addons_report")) return;

		var started = haxe.Timer.stamp();
		Context.onAfterGenerate(function()
		{
			var seconds = Math.round((haxe.Timer.stamp() - started) * 100) / 100;
			var target = Context.defined("android") ? "android" : (Context.defined("ios") ? "ios" : (Context.defined("windows") ? "windows" : (Context.defined("mac") ? "mac" : (Context.defined("linux") ? "linux" : "cpp"))));
			var mode = Context.defined("debug") ? "debug" : "release";
			Sys.println('lime-addons: $target $mode, profile $profile, compile cache ${cachePath == null ? "off" : cachePath}, Haxe finished in ${seconds}s');
		});
	}

	static function setupRelease():Void
	{
		if (Context.defined("debug")) return;
		if (has("lime_addons_no_traces")) Compiler.define("no-traces");
	}

	public static function has(name:String):Bool
	{
		if (Context.defined(name)) return true;
		var value = Sys.getEnv(name);
		return value != null && value != "";
	}

	public static function value(name:String):Null<String>
	{
		if (Context.defined(name)) return Context.definedValue(name);
		var env = Sys.getEnv(name);
		return env == null || env == "" ? null : env;
	}

	public static function homeDirectory():Null<String>
	{
		for (name in ["HOME", "USERPROFILE"])
		{
			var home = Sys.getEnv(name);
			if (home != null && home != "") return Path.normalize(home);
		}
		return null;
	}

	static function setupCache():Void
	{
		if (has("lime_addons_no_cache")) return;

		cachePath = value("HXCPP_COMPILE_CACHE");

		if (cachePath == null)
		{
			var root = value("lime_addons_cache");
			if (root == null)
			{
				var home = homeDirectory();
				if (home == null) return;
				root = Path.join([home, ".hxcpp_cache"]);
			}

			try
			{
				if (!FileSystem.exists(root)) FileSystem.createDirectory(root);
			}
			catch (e:Dynamic)
			{
				Context.warning('lime-addons: could not create the compile cache at $root', Context.currentPos());
				return;
			}

			cachePath = root;
			Compiler.define("HXCPP_COMPILE_CACHE", root);
		}

		if (!has("HXCPP_CACHE_MB"))
		{
			var size = value("lime_addons_cache_mb");
			Compiler.define("HXCPP_CACHE_MB", size == null ? "4096" : size);
		}
	}

	static function setupJumbo():Void
	{
		if (jumbo == null || has("HXCPP_JUMBO") || has("HXCPP_NO_JUMBO")) return;
		if (jumbo == "0" || jumbo == "off" || jumbo == "false") return;
		Compiler.define("HXCPP_JUMBO", jumbo == "1" ? "auto" : jumbo);
	}

	static function setupProfile():Void
	{
		jumbo = value("lime_addons_jumbo");
		var name = value("lime_addons_profile");
		if (name == null) return;

		profile = name.toLowerCase();

		switch (profile)
		{
			case "fast":
				Compiler.define("HXCPP_FAST_LINK");
				if (jumbo == null) jumbo = "auto";
			case "speed":
				if (Context.defined("debug")) return;
				Compiler.define("HXCPP_OPTIMIZE_LINK");
				if (isApple()) Compiler.define("HXCPP_LTO_THIN");
				if (!has("lime_addons_keep_traces")) Compiler.define("no-traces");
			case "balanced":
			default:
				Context.warning('lime-addons: unknown profile "$name", use fast, balanced or speed', Context.currentPos());
				profile = "balanced";
		}
	}

	static function isApple():Bool
	{
		for (name in ["ios", "iphoneos", "iphonesim", "mac", "macos", "tvos", "appletvos"])
			if (Context.defined(name)) return true;
		return false;
	}
}
#end
