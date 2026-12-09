import struct


def manifest_info(data):
    strings = []
    result = {"meta_data": {}}
    pos = struct.unpack_from("<H", data, 2)[0]
    while pos < len(data):
        kind, header, size = struct.unpack_from("<HHI", data, pos)
        if size < header or not size:
            raise ValueError("Invalid Android XML chunk")
        if kind == 1:
            count, _, flags, start = struct.unpack_from("<IIII", data, pos + 8)
            offsets = struct.unpack_from("<" + "I" * count, data, pos + header)

            def length(at, wide):
                if wide:
                    n = struct.unpack_from("<H", data, at)[0]
                    return (((n & 0x7fff) << 16) | struct.unpack_from("<H", data, at + 2)[0], at + 4) if n & 0x8000 else (n, at + 2)
                n = data[at]
                return (((n & 0x7f) << 8) | data[at + 1], at + 2) if n & 0x80 else (n, at + 1)

            for offset in offsets:
                at = pos + start + offset
                if flags & 0x100:
                    _, at = length(at, False)
                    n, at = length(at, False)
                    strings.append(data[at:at + n].decode("utf-8"))
                else:
                    n, at = length(at, True)
                    strings.append(data[at:at + n * 2].decode("utf-16le"))
        elif kind == 0x102:
            name = strings[struct.unpack_from("<I", data, pos + 20)[0]]
            start, attr_size, count = struct.unpack_from("<HHH", data, pos + 24)
            attrs = {}
            for i in range(count):
                at = pos + 16 + start + i * attr_size
                _, key, raw, _, _, value_kind, value = struct.unpack_from("<IIIHBBI", data, at)
                if raw != 0xffffffff:
                    value = strings[raw]
                elif value_kind == 3:
                    value = strings[value]
                elif value_kind == 0x12:
                    value = bool(value)
                attrs[strings[key]] = value
            if name == "manifest":
                result.update(package=attrs["package"], version_code=attrs.get("versionCode", 1), version_name=attrs.get("versionName", ""))
            elif name == "uses-sdk":
                result.update(min_sdk=attrs.get("minSdkVersion", 22), target_sdk=attrs.get("targetSdkVersion", 22))
            elif name == "meta-data" and "name" in attrs and "value" in attrs:
                result["meta_data"][attrs["name"]] = attrs["value"]
        pos += size
    return result


