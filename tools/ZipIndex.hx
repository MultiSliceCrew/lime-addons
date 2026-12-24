import haxe.io.Bytes;
import haxe.zip.FlushMode;
import haxe.zip.Uncompress;
import sys.io.File;
import sys.io.FileInput;
import sys.io.FileSeek;

typedef ZipItem =
{
	path:String,
	size:Float,
	packed:Float,
	stored:Bool,
	header:Float
}

class ZipIndex
{
	public var items(default, null):Array<ZipItem> = [];
	public var signed(default, null):Bool = false;

	var input:FileInput;

	public function new(path:String)
	{
		input = File.read(path, true);
		input.seek(0, SeekEnd);
		var length = input.tell();
		var tailSize = length < 65557 ? length : 65557;
		input.seek(length - tailSize, SeekBegin);
		var tail = input.read(tailSize);
		var end = tailSize - 22;
		while (end >= 0 && tail.getInt32(end) != 0x06054b50)
			end--;
		if (end < 0) throw "not a zip file";

		var count = tail.getUInt16(end + 10);
		var size = tail.getInt32(end + 12);
		var offset = tail.getInt32(end + 16);
		if (offset < 0 || size < 0) throw "zip files over 2 GB are not supported";

		if (offset >= 16)
		{
			input.seek(offset - 16, SeekBegin);
			signed = input.read(16).toString() == "APK Sig Block 42";
		}

		input.seek(offset, SeekBegin);
		var directory = input.read(size);
		var position = 0;
		for (i in 0...count)
		{
			if (position + 46 > size || directory.getInt32(position) != 0x02014b50) break;
			var name = directory.getUInt16(position + 28);
			items.push({
				path: directory.getString(position + 46, name),
				stored: directory.getUInt16(position + 10) == 0,
				packed: unsigned(directory.getInt32(position + 20)),
				size: unsigned(directory.getInt32(position + 24)),
				header: unsigned(directory.getInt32(position + 42))
			});
			position += 46 + name + directory.getUInt16(position + 30) + directory.getUInt16(position + 32);
		}
	}

	public function find(path:String):Null<ZipItem>
	{
		for (item in items)
			if (item.path == path) return item;
		return null;
	}

	public function dataOffset(item:ZipItem):Int
	{
		input.seek(Std.int(item.header), SeekBegin);
		var header = input.read(30);
		return Std.int(item.header) + 30 + header.getUInt16(26) + header.getUInt16(28);
	}

	public function read(item:ZipItem):Bytes
	{
		var output = new haxe.io.BytesOutput();
		copy(item, output);
		return output.getBytes();
	}

	public function extract(item:ZipItem, target:String):Void
	{
		var output = File.write(target, true);
		copy(item, output);
		output.close();
	}

	public function close():Void
	{
		input.close();
	}

	function copy(item:ZipItem, output:haxe.io.Output):Void
	{
		input.seek(dataOffset(item), SeekBegin);
		var left = Std.int(item.packed);
		var chunk = Bytes.alloc(1 << 18);
		if (item.stored)
		{
			while (left > 0)
			{
				var count = input.readBytes(chunk, 0, left < chunk.length ? left : chunk.length);
				output.writeFullBytes(chunk, 0, count);
				left -= count;
			}
			return;
		}

		var inflate = new Uncompress(-15);
		inflate.setFlushMode(FlushMode.SYNC);
		var unpacked = Bytes.alloc(1 << 20);
		var done = false;
		while (left > 0 && !done)
		{
			var count = input.readBytes(chunk, 0, left < chunk.length ? left : chunk.length);
			left -= count;
			var position = 0;
			while (position < count && !done)
			{
				var result = inflate.execute(chunk, position, unpacked, 0);
				output.writeFullBytes(unpacked, 0, result.write);
				position += result.read;
				done = result.done;
				if (result.read == 0 && result.write == 0) break;
				while (position == count && result.write == unpacked.length && !done)
				{
					result = inflate.execute(chunk, position, unpacked, 0);
					output.writeFullBytes(unpacked, 0, result.write);
					done = result.done;
				}
			}
		}
		inflate.close();
	}

	static function unsigned(value:Int):Float
	{
		return value < 0 ? value + 4294967296.0 : value;
	}
}
