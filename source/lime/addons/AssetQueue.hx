package lime.addons;

import haxe.io.Bytes;

class AssetQueue
{
	public var total(default, null):Int = 0;
	public var loaded(default, null):Int = 0;
	public var failed(default, null):Int = 0;
	public var progress(get, never):Float;
	public var finished(get, never):Bool;
	public var started(default, null):Bool = false;
	public var onProgress:Null<Float->Void> = null;
	public var onComplete:Null<Void->Void> = null;
	public var onError:Null<(path:String, message:String) -> Void> = null;

	var entries:Array<{path:String, work:Void->Dynamic, done:Null<Dynamic->Void>}> = [];

	public function new() {}

	public function addBytes(path:String, ?done:Bytes->Void):AssetQueue
	{
		return add(path, () -> readBytes(path), cast done);
	}

	public function addText(path:String, ?done:String->Void):AssetQueue
	{
		return add(path, () -> readBytes(path).toString(), cast done);
	}

	#if lime
	public function addImage(path:String, ?done:lime.graphics.Image->Void):AssetQueue
	{
		return add(path, function():Dynamic
		{
			var image = lime.graphics.Image.fromBytes(readBytes(path));
			if (image == null) throw 'Could not decode $path';
			return image;
		}, cast done);
	}
	#end

	public function add(path:String, work:Void->Dynamic, ?done:Dynamic->Void):AssetQueue
	{
		entries.push({path: path, work: work, done: done});
		total++;
		if (started) runEntry(entries[entries.length - 1]);
		return this;
	}

	public function start():AssetQueue
	{
		if (started) return this;
		started = true;
		if (entries.length == 0)
		{
			complete();
			return this;
		}
		for (entry in entries)
			runEntry(entry);
		return this;
	}

	function runEntry(entry:{path:String, work:Void->Dynamic, done:Null<Dynamic->Void>}):Void
	{
		Jobs.run(entry.work, function(value:Dynamic):Void
		{
			loaded++;
			if (entry.done != null) entry.done(value);
			step();
		}, function(message:String):Void
		{
			failed++;
			if (onError != null) onError(entry.path, message);
			step();
		});
	}

	function step():Void
	{
		if (onProgress != null) onProgress(progress);
		if (finished) complete();
	}

	function complete():Void
	{
		var callback = onComplete;
		onComplete = null;
		if (callback != null) callback();
	}

	function get_progress():Float
	{
		return total == 0 ? 1 : (loaded + failed) / total;
	}

	function get_finished():Bool
	{
		return started && loaded + failed >= total;
	}

	static function readBytes(path:String):Bytes
	{
		#if sys
		if (sys.FileSystem.exists(path)) return sys.io.File.getBytes(path);
		#end
		#if lime
		var bytes = lime.utils.Assets.getBytes(path);
		if (bytes != null) return bytes;
		#end
		throw 'File not found: $path';
	}
}
