package lime.addons.macro;

import haxe.macro.Expr;
#if macro
import haxe.macro.Context;
#end

class BuildInfo
{
	public static macro function profileValue():ExprOf<String>
	{
		var name = Context.definedValue("lime_addons_profile");
		return macro $v{name == null ? "balanced" : name.toLowerCase()};
	}

	public static macro function timeValue():ExprOf<Float>
	{
		return macro $v{Date.now().getTime()};
	}

	public static macro function compileCacheValue():ExprOf<Bool>
	{
		var path = Context.definedValue("HXCPP_COMPILE_CACHE");
		if (path == null) path = Sys.getEnv("HXCPP_COMPILE_CACHE");
		return macro $v{path != null && path != ""};
	}
}
