package lime.addons;

class LimeAddons
{
	public static inline var VERSION:String = "1.4.0";

	public static var profile(get, never):String;
	public static var buildTime(get, never):Date;
	public static var compileCache(get, never):Bool;

	static inline function get_profile():String
	{
		return lime.addons.macro.BuildInfo.profileValue();
	}

	static inline function get_buildTime():Date
	{
		return Date.fromTime(lime.addons.macro.BuildInfo.timeValue());
	}

	static inline function get_compileCache():Bool
	{
		return lime.addons.macro.BuildInfo.compileCacheValue();
	}
}
