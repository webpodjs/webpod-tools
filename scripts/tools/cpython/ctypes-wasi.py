"""ctypes for @webpodjs/tool-cpython: CPython's WASI build has no _ctypes (libffi has no WASI port), so there are no
foreign function calls. What is here imports and works as plain Python: the type names (c_int and the others, their
value), Structure, Union, Array, POINTER and pointer, sizeof of wasm32's sizes, get_errno. Loading a library fails as
for one that is not there (CDLL, PyDLL, cdll.<name>: OSError); so do the calls that need memory or a function
(addressof, cast, memmove, string_at, create_string_buffer, a CFUNCTYPE's callback: OSError), and a symbol of
pythonapi (AttributeError). ctypes.util.find_library finds nothing (None). Programs that try ctypes and fall back on
those errors run as on a system without the library (debugpy, pydevd).
"""
import sys as _sys

__version__ = "1.1.0"
_webpod_no_ffi = True

RTLD_LOCAL = 0
RTLD_GLOBAL = 256
DEFAULT_MODE = RTLD_LOCAL
FUNCFLAG_CDECL = 1
FUNCFLAG_PYTHONAPI = 4
FUNCFLAG_USE_ERRNO = 8
FUNCFLAG_USE_LASTERROR = 16


class ArgumentError(Exception):
    pass


def _no_ffi(what="this"):
    raise OSError("ctypes: %s needs a foreign function interface, which CPython's WASI build has not" % what)


class _CData:
    _size_ = 0

    @classmethod
    def from_address(cls, address):
        _no_ffi("from_address")

    @classmethod
    def from_buffer(cls, source, offset=0):
        _no_ffi("from_buffer")

    @classmethod
    def from_buffer_copy(cls, source, offset=0):
        _no_ffi("from_buffer_copy")

    @classmethod
    def in_dll(cls, library, name):
        _no_ffi("in_dll")

    @classmethod
    def from_param(cls, obj):
        return obj


class _SimpleCData(_CData):
    _type_ = None

    def __init__(self, value=None):
        self.value = self._default if value is None else value

    def __repr__(self):
        return "%s(%r)" % (type(self).__name__, self.value)

    def __bool__(self):
        return bool(self.value)


def _simple(name, code, size, default=0):
    return type(name, (_SimpleCData,), {"_type_": code, "_size_": size, "_default": default})


# wasm32: int and long 4 bytes, pointers 4, long long 8, long double 16
c_bool = _simple("c_bool", "?", 1, False)
c_char = _simple("c_char", "c", 1, b"\0")
c_wchar = _simple("c_wchar", "u", 4, "\0")
c_byte = _simple("c_byte", "b", 1)
c_ubyte = _simple("c_ubyte", "B", 1)
c_short = _simple("c_short", "h", 2)
c_ushort = _simple("c_ushort", "H", 2)
c_int = _simple("c_int", "i", 4)
c_uint = _simple("c_uint", "I", 4)
c_long = _simple("c_long", "l", 4)
c_ulong = _simple("c_ulong", "L", 4)
c_longlong = _simple("c_longlong", "q", 8)
c_ulonglong = _simple("c_ulonglong", "Q", 8)
c_float = _simple("c_float", "f", 4, 0.0)
c_double = _simple("c_double", "d", 8, 0.0)
c_longdouble = _simple("c_longdouble", "g", 16, 0.0)
c_char_p = _simple("c_char_p", "z", 4, None)
c_wchar_p = _simple("c_wchar_p", "Z", 4, None)
c_void_p = _simple("c_void_p", "P", 4, None)
py_object = _simple("py_object", "O", 4, None)
c_voidp = c_void_p
c_int8, c_int16, c_int32, c_int64 = c_byte, c_short, c_int, c_longlong
c_uint8, c_uint16, c_uint32, c_uint64 = c_ubyte, c_ushort, c_uint, c_ulonglong
c_size_t, c_ssize_t = c_uint, c_int
c_time_t = c_longlong


class _StructUnion(_CData):
    _fields_ = ()

    def __init__(self, *args, **kw):
        names = [f[0] for f in type(self)._fields_]
        for name, value in zip(names, args):
            setattr(self, name, value)
        for name, value in kw.items():
            setattr(self, name, value)


class Structure(_StructUnion):
    pass


class Union(_StructUnion):
    pass


BigEndianStructure = LittleEndianStructure = Structure
BigEndianUnion = LittleEndianUnion = Union


class Array(_CData):
    _length_ = 0
    _type_ = None

    def __init__(self, *args):
        self._items = list(args) + [None] * max(0, self._length_ - len(args))

    def __len__(self):
        return self._length_

    def __getitem__(self, i):
        return self._items[i]

    def __setitem__(self, i, v):
        self._items[i] = v


class _Pointer(_CData):
    _type_ = None
    _size_ = 4

    def __init__(self, obj=None):
        self.contents = obj

    def __bool__(self):
        return self.contents is not None


_pointer_types = {}


def POINTER(cls):
    if cls not in _pointer_types:
        name = "LP_" + getattr(cls, "__name__", str(cls))
        _pointer_types[cls] = type(name, (_Pointer,), {"_type_": cls})
    return _pointer_types[cls]


def pointer(obj):
    return POINTER(type(obj))(obj)


def SetPointerType(pointer, cls):
    pointer._type_ = cls


def sizeof(obj):
    t = obj if isinstance(obj, type) else type(obj)
    if issubclass(t, Array):
        return t._length_ * sizeof(t._type_) if t._type_ is not None else 0
    if issubclass(t, _StructUnion):
        sizes = [sizeof(f[1]) for f in t._fields_]
        return (max(sizes, default=0) if issubclass(t, Union) else sum(sizes))
    return getattr(t, "_size_", 0)


def alignment(obj):
    return min(sizeof(obj), 8) or 1


def byref(obj, offset=0):
    return obj


def addressof(obj):
    _no_ffi("addressof")


def cast(obj, typ):
    _no_ffi("cast")


def memmove(dst, src, count):
    _no_ffi("memmove")


def memset(dst, c, count):
    _no_ffi("memset")


def string_at(ptr, size=-1):
    _no_ffi("string_at")


def wstring_at(ptr, size=-1):
    _no_ffi("wstring_at")


def resize(obj, size):
    _no_ffi("resize")


def create_string_buffer(init, size=None):
    _no_ffi("create_string_buffer")


def create_unicode_buffer(init, size=None):
    _no_ffi("create_unicode_buffer")


_errno = 0


def get_errno():
    return _errno


def set_errno(value):
    global _errno
    old, _errno = _errno, value
    return old


def CFUNCTYPE(restype, *argtypes, use_errno=False, use_last_error=False):
    class CFunctionType(_CData):
        _argtypes_ = argtypes
        _restype_ = restype
        _flags_ = FUNCFLAG_CDECL

        def __init__(self, *args):
            _no_ffi("a C function pointer")
    return CFunctionType


def PYFUNCTYPE(restype, *argtypes):
    return CFUNCTYPE(restype, *argtypes)


class CDLL:
    """A library: none can be loaded (OSError, as for one that is not there)."""
    _func_flags_ = FUNCFLAG_CDECL

    def __init__(self, name, mode=DEFAULT_MODE, handle=None, use_errno=False, use_last_error=False, winmode=None):
        raise OSError("%s: cannot open shared object file: CPython's WASI build loads no libraries" % (name,))


class PyDLL(CDLL):
    pass


class _PythonAPI:
    """pythonapi: CPython's own C API, which ctypes would call through libffi: no symbol is there (AttributeError)."""
    _name = "python api"

    def __getattr__(self, name):
        if name.startswith("__"):
            raise AttributeError(name)
        raise AttributeError("pythonapi: %s: no foreign function interface on WASI" % name)

    __getitem__ = __getattr__

    def __repr__(self):
        return "<ctypes.pythonapi (no foreign function interface on WASI)>"


pythonapi = _PythonAPI()


class LibraryLoader:
    def __init__(self, dlltype):
        self._dlltype = dlltype

    def __getattr__(self, name):
        if name.startswith("_"):
            raise AttributeError(name)
        return self._dlltype(name)

    def __getitem__(self, name):
        return getattr(self, name)

    def LoadLibrary(self, name):
        return self._dlltype(name)


cdll = LibraryLoader(CDLL)
pydll = LibraryLoader(PyDLL)
