package lime.addons;

import haxe.Json;
import haxe.Timer;

typedef TraceEvent =
{
	var name:String;
	var start:Float;
	var length:Float;
	var thread:Int;
	var kind:String;
	var value:Float;
}

class TraceRecorder
{
	public static var recording(default, null):Bool = false;
	public static var maxEvents:Int = 200000;
	public static var count(get, never):Int;
	public static var seconds(get, never):Float;

	static var events:Array<TraceEvent> = [];
	static var open:Map<String, Float> = [];
	static var threads:Array<{id:Dynamic, name:String}> = [];
	static var began:Float = 0;
	static var ended:Float = 0;
	static var lastFrame:Float = -1;
	static var lastMemory:Float = 0;
	static var listener:Null<Float->Void> = null;
	#if target.threaded
	static var lock:sys.thread.Mutex = new sys.thread.Mutex();
	#end

	public static function start():Void
	{
		if (recording) return;
		events = [];
		open = [];
		threads = [];
		threadNumber("Main");
		began = Timer.stamp();
		ended = 0;
		lastFrame = -1;
		recording = true;

		#if lime
		var app = lime.app.Application.current;
		if (app != null)
		{
			listener = _ -> frame();
			app.onUpdate.add(listener);
		}
		#end
	}

	public static function stop():Void
	{
		if (!recording) return;
		recording = false;
		ended = Timer.stamp();

		#if lime
		var app = lime.app.Application.current;
		if (app != null && listener != null) app.onUpdate.remove(listener);
		#end
		listener = null;
	}

	public static function begin(name:String):Void
	{
		if (!recording) return;
		var key = threadNumber() + ":" + name;
		acquire();
		open.set(key, Timer.stamp());
		release();
	}

	public static function end(name:String):Void
	{
		if (!recording) return;
		var now = Timer.stamp();
		var thread = threadNumber();
		var key = thread + ":" + name;
		acquire();
		var start = open.get(key);
		open.remove(key);
		release();
		if (start != null) push({name: name, start: start, length: now - start, thread: thread, kind: "X", value: 0});
	}

	public static function measure<T>(name:String, work:Void->T):T
	{
		if (!recording) return work();
		var start = Timer.stamp();
		try
		{
			var result = work();
			add(name, start, Timer.stamp() - start);
			return result;
		}
		catch (e:Dynamic)
		{
			add(name, start, Timer.stamp() - start);
			throw e;
		}
	}

	public static function add(name:String, startStamp:Float, lengthSeconds:Float):Void
	{
		if (recording) push({name: name, start: startStamp, length: lengthSeconds, thread: threadNumber(), kind: "X", value: 0});
	}

	public static function mark(name:String):Void
	{
		if (recording) push({name: name, start: Timer.stamp(), length: 0, thread: threadNumber(), kind: "i", value: 0});
	}

	public static function counter(name:String, value:Float):Void
	{
		if (recording) push({name: name, start: Timer.stamp(), length: 0, thread: 0, kind: "C", value: value});
	}

	public static function nameThread(name:String):Void
	{
		threadNumber(name);
	}

	public static function toJSON():String
	{
		acquire();
		var list = events.copy();
		var names = [for (thread in threads) thread.name];
		release();

		var buffer = new StringBuf();
		buffer.add('{"displayTimeUnit":"ms","traceEvents":[');
		for (index in 0...names.length)
		{
			if (index > 0) buffer.add(",");
			buffer.add('{"name":"thread_name","ph":"M","pid":1,"tid":$index,"args":{"name":${Json.stringify(names[index])}}}');
		}
		for (event in list)
		{
			buffer.add(',\n{"name":');
			buffer.add(Json.stringify(event.name));
			buffer.add(',"ph":"');
			buffer.add(event.kind);
			buffer.add('","pid":1,"tid":');
			buffer.add(event.thread);
			buffer.add(',"ts":');
			buffer.add(microseconds(event.start - began));
			switch (event.kind)
			{
				case "X":
					buffer.add(',"dur":');
					buffer.add(microseconds(event.length));
				case "C":
					buffer.add(',"args":{"value":');
					buffer.add(event.value);
					buffer.add("}");
				default:
					buffer.add(',"s":"t"');
			}
			buffer.add("}");
		}
		buffer.add("]}");
		return buffer.toString();
	}

	#if sys
	public static function save(path:String):Bool
	{
		try
		{
			var folder = haxe.io.Path.directory(path);
			if (folder != "" && !sys.FileSystem.exists(folder)) sys.FileSystem.createDirectory(folder);
			sys.io.File.saveContent(path, toJSON());
			return true;
		}
		catch (e:Dynamic)
		{
			return false;
		}
	}
	#end

	public static function report(limit:Int = 15):String
	{
		var totals = new Map<String, {calls:Int, total:Float, worst:Float}>();
		acquire();
		for (event in events)
		{
			if (event.kind != "X") continue;
			var entry = totals.get(event.name);
			if (entry == null)
			{
				entry = {calls: 0, total: 0, worst: 0};
				totals.set(event.name, entry);
			}
			entry.calls++;
			entry.total += event.length;
			if (event.length > entry.worst) entry.worst = event.length;
		}
		release();

		var names = [for (name in totals.keys()) name];
		names.sort((a, b) -> totals.get(a).total > totals.get(b).total ? -1 : (totals.get(a).total < totals.get(b).total ? 1 : 0));
		return [for (name in names.slice(0, limit))
		{
			var entry = totals.get(name);
			'$name: ${entry.calls} calls, avg ${milliseconds(entry.total / entry.calls)} ms, worst ${milliseconds(entry.worst)} ms, total ${milliseconds(entry.total)} ms';
		}].join("\n");
	}

	static function frame():Void
	{
		var now = Timer.stamp();
		if (lastFrame >= 0) push({name: "Frame", start: lastFrame, length: now - lastFrame, thread: 0, kind: "X", value: 0});
		lastFrame = now;
		#if cpp
		if (now - lastMemory >= 0.25)
		{
			lastMemory = now;
			counter("Memory (MB)", Math.round(cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE) / 1048576 * 10) / 10);
		}
		#end
	}

	static function push(event:TraceEvent):Void
	{
		acquire();
		if (events.length < maxEvents) events.push(event);
		release();
	}

	static function threadNumber(?name:String):Int
	{
		#if target.threaded
		var current = sys.thread.Thread.current();
		acquire();
		var index = 0;
		while (index < threads.length && threads[index].id != current)
			index++;
		if (index == threads.length) threads.push({id: current, name: name ?? 'Thread $index'});
		else if (name != null) threads[index].name = name;
		release();
		return index;
		#else
		if (threads.length == 0) threads.push({id: null, name: name ?? "Main"});
		return 0;
		#end
	}

	static inline function acquire():Void
	{
		#if target.threaded
		lock.acquire();
		#end
	}

	static inline function release():Void
	{
		#if target.threaded
		lock.release();
		#end
	}

	static function microseconds(value:Float):Float
	{
		return Math.round(value * 10000000) / 10;
	}

	static function milliseconds(value:Float):Float
	{
		return Math.round(value * 100000) / 100;
	}

	static function get_count():Int
	{
		return events.length;
	}

	static function get_seconds():Float
	{
		return began == 0 ? 0 : (recording ? Timer.stamp() : ended) - began;
	}
}
