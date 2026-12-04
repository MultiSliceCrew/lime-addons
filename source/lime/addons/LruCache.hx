package lime.addons;

class LruCache<T>
{
	public var maxEntries:Int;
	public var maxSize:Float;
	public var size(default, null):Float = 0;
	public var length(get, never):Int;
	public var hits(default, null):Int = 0;
	public var misses(default, null):Int = 0;
	public var sizeOf:Null<T->Float> = null;
	public var onEvict:Null<(key:String, value:T) -> Void> = null;

	var values:Map<String, T> = [];
	var sizes:Map<String, Float> = [];
	var order:Array<String> = [];

	public function new(maxEntries:Int = 0, maxSize:Float = 0, ?sizeOf:T->Float)
	{
		this.maxEntries = maxEntries;
		this.maxSize = maxSize;
		this.sizeOf = sizeOf;
	}

	public function get(key:String):Null<T>
	{
		if (!values.exists(key))
		{
			misses++;
			return null;
		}
		hits++;
		touch(key);
		return values.get(key);
	}

	public function peek(key:String):Null<T>
	{
		return values.get(key);
	}

	public function exists(key:String):Bool
	{
		return values.exists(key);
	}

	public function set(key:String, value:T):T
	{
		if (values.exists(key)) removeEntry(key, false);
		var entrySize:Float = sizeOf != null ? sizeOf(value) : 0;
		values.set(key, value);
		sizes.set(key, entrySize);
		size += entrySize;
		order.push(key);
		trim();
		return value;
	}

	public function getOrCreate(key:String, create:Void->T):T
	{
		var value = get(key);
		if (value != null) return value;
		return set(key, create());
	}

	public function remove(key:String):Bool
	{
		return removeEntry(key, true);
	}

	public function clear(evict:Bool = true):Void
	{
		for (key in order.copy())
			removeEntry(key, evict);
		hits = misses = 0;
	}

	public function keys():Array<String>
	{
		return order.copy();
	}

	public function trim():Void
	{
		while (order.length > 0 && ((maxEntries > 0 && order.length > maxEntries) || (maxSize > 0 && size > maxSize)))
			removeEntry(order[0], true);
	}

	function touch(key:String):Void
	{
		var index = order.indexOf(key);
		if (index >= 0 && index < order.length - 1)
		{
			order.splice(index, 1);
			order.push(key);
		}
	}

	function removeEntry(key:String, evict:Bool):Bool
	{
		if (!values.exists(key)) return false;
		var value = values.get(key);
		size -= sizes.get(key);
		values.remove(key);
		sizes.remove(key);
		order.remove(key);
		if (evict && onEvict != null) onEvict(key, value);
		return true;
	}

	function get_length():Int
	{
		return order.length;
	}
}
