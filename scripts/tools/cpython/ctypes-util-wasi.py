"""ctypes.util for @webpodjs/tool-cpython: CPython's WASI build loads no libraries (ctypes/__init__.py), so none is
found."""


def find_library(name):
    return None
