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
			if (target != null && target.displayMode != null) rate = target.displayMode.refreshRate;
			if (rate <= 0)
			{
				var display = System.getDisplay(0);
				if (display != null && display.currentMode != null) rate = display.currentMode.refreshRate;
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
}
