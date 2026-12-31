package lime.addons;

import lime.app.Application;
import lime.system.System;
import lime.ui.Window;

class FrameRate
{
	public static function displayRate(?window:Window, fallback:Int = 60):Int
	{
		var target = window != null ? window : (Application.current != null ? Application.current.window : null);
		var rate = 0;

		try
		{
			if (target != null && target.displayMode != null) rate = Math.round(target.displayMode.refreshRate);
			if (rate <= 0)
			{
				var display = System.getDisplay(0);
				if (display != null && display.currentMode != null) rate = Math.round(display.currentMode.refreshRate);
			}
		}
		catch (e:Dynamic)
		{
			rate = 0;
		}

		return rate > 0 ? rate : fallback;
	}

	public static function clamp(rate:Int, min:Int = 60, max:Int = 0):Int
	{
		if (rate < min) rate = min;
		if (max > 0 && rate > max) rate = max;
		return rate;
	}

	public static function matchDisplay(?window:Window, min:Int = 60, max:Int = 0):Int
	{
		var target = window != null ? window : (Application.current != null ? Application.current.window : null);
		var rate = clamp(displayRate(target), min, max);
		if (target != null) target.frameRate = rate;
		return rate;
	}

	public static var backgroundRate:Int = 10;
	public static var throttling(default, null):Bool = false;

	static var throttledWindow:Null<Window> = null;
	static var savedRate:Float = 0;
	static var throttled:Bool = false;

	public static function throttleInBackground(?window:Window, rate:Int = 10):Void
	{
		var target = window != null ? window : (Application.current != null ? Application.current.window : null);
		if (target == null) return;

		stopThrottling();
		backgroundRate = rate < 1 ? 1 : rate;
		throttledWindow = target;
		throttling = true;

		target.onFocusOut.add(lower);
		target.onMinimize.add(lower);
		target.onFocusIn.add(restore);
		target.onRestore.add(restore);
	}

	public static function stopThrottling():Void
	{
		var target = throttledWindow;
		if (target != null)
		{
			restore();
			target.onFocusOut.remove(lower);
			target.onMinimize.remove(lower);
			target.onFocusIn.remove(restore);
			target.onRestore.remove(restore);
		}
		throttledWindow = null;
		throttling = false;
	}

	static function lower():Void
	{
		var target = throttledWindow;
		if (target == null || throttled) return;
		savedRate = target.frameRate;
		throttled = true;
		target.frameRate = backgroundRate;
	}

	static function restore():Void
	{
		var target = throttledWindow;
		if (target == null || !throttled) return;
		throttled = false;
		target.frameRate = savedRate > 0 ? savedRate : displayRate(target);
	}
}
