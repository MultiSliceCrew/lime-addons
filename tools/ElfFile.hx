import haxe.io.Bytes;
import sys.io.File;
import sys.io.FileInput;
import sys.io.FileSeek;

class ElfFile
{
	public var is64(default, null):Bool;
	public var machine(default, null):Int;
	public var pageAlignment(default, null):Int = 0x7fffffff;
	public var needed(default, null):Array<String> = [];
	public var soname(default, null):String = "";
	public var textRelocations(default, null):Bool = false;
	public var relr(default, null):Int = 0;
	public var packedRelocations(default, null):Bool = false;
	public var defined(default, null):Map<String, Bool> = [];
	public var undefined(default, null):Array<String> = [];

	var input:FileInput;

	public function new(path:String)
	{
		input = File.read(path, true);
		try
		{
			parse();
		}
		catch (e:Dynamic)
		{
			input.close();
			throw e;
		}
		input.close();
	}

	function parse():Void
	{
		var header = block(0, 64);
		if (header.getInt32(0) != 0x464c457f) throw "not an ELF file";
		is64 = header.get(4) == 2;
		if (header.get(5) != 1) throw "big endian ELF files are not supported";
		machine = header.getUInt16(18);

		var segments = word(header, is64 ? 32 : 28);
		var segmentSize = header.getUInt16(is64 ? 54 : 42);
		var segmentCount = header.getUInt16(is64 ? 56 : 44);
		var table = block(segments, segmentSize * segmentCount);
		var dynamicOffset = 0;
		var dynamicSize = 0;
		for (i in 0...segmentCount)
		{
			var at = i * segmentSize;
			switch (table.getInt32(at))
			{
				case 1:
					var alignment = word(table, at + (is64 ? 48 : 28));
					if (alignment < pageAlignment) pageAlignment = alignment;
				case 2:
					dynamicOffset = word(table, at + (is64 ? 8 : 4));
					dynamicSize = word(table, at + (is64 ? 32 : 16));
				default:
			}
		}
		if (dynamicSize == 0) return;

		var sections = word(header, is64 ? 40 : 32);
		var sectionSize = header.getUInt16(is64 ? 58 : 46);
		var sectionCount = header.getUInt16(is64 ? 60 : 48);
		var symbols:Bytes = null;
		var strings:Bytes = null;
		if (sections > 0 && sectionCount > 0)
		{
			table = block(sections, sectionSize * sectionCount);
			for (i in 0...sectionCount)
			{
				var at = i * sectionSize;
				if (table.getInt32(at + 4) != 11) continue;
				symbols = sectionData(table, at);
				strings = sectionData(table, table.getInt32(at + (is64 ? 40 : 24)) * sectionSize);
			}
		}
		if (strings == null) throw "it has no dynamic symbol section";

		var step = is64 ? 16 : 8;
		var dynamics = block(dynamicOffset, dynamicSize);
		for (i in 0...Std.int(dynamicSize / step))
		{
			var tag = dynamics.getInt32(i * step);
			var value = word(dynamics, i * step + (is64 ? 8 : 4));
			switch (tag)
			{
				case 0:
					break;
				case 1:
					needed.push(text(strings, value));
				case 14:
					soname = text(strings, value);
				case 22:
					textRelocations = true;
				case 30:
					if (value & 4 != 0) textRelocations = true;
				case 36:
					relr = 30;
				case 0x6fffe000:
					relr = 28;
				case 0x6000000f, 0x60000011:
					packedRelocations = true;
				default:
			}
		}

		step = is64 ? 24 : 16;
		for (i in 1...Std.int(symbols.length / step))
		{
			var at = i * step;
			var name = text(strings, symbols.getInt32(at));
			if (name == "") continue;
			if (symbols.getUInt16(at + (is64 ? 6 : 14)) != 0) defined.set(name, true);
			else if (symbols.get(at + (is64 ? 4 : 12)) >> 4 == 1) undefined.push(name);
		}
	}

	function sectionData(table:Bytes, at:Int):Bytes
	{
		return block(word(table, at + (is64 ? 24 : 16)), word(table, at + (is64 ? 32 : 20)));
	}

	function block(offset:Int, size:Int):Bytes
	{
		input.seek(offset, SeekBegin);
		return input.read(size);
	}

	function word(bytes:Bytes, at:Int):Int
	{
		return bytes.getInt32(at);
	}

	static function text(strings:Bytes, at:Int):String
	{
		var end = at;
		while (end < strings.length && strings.get(end) != 0)
			end++;
		return strings.getString(at, end - at);
	}
}
