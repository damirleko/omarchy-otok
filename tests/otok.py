"""Loads watch.py and news.py of damir.otok as modules, without running them.

OTOK_DIR points at another copy of the plugin (default: parent repo if src/watch.py
is there, otherwise the installed plugin). DIR is its src folder.
"""
import importlib.util, os

_REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_DEFAULT = _REPO if os.path.isfile(os.path.join(_REPO, "src", "watch.py")) else os.path.expanduser("~/.config/omarchy/plugins/damir.otok")
DIR = os.path.join(os.environ.get("OTOK_DIR", _DEFAULT), "src")


def load(name):
    spec = importlib.util.spec_from_file_location("otok_" + name, os.path.join(DIR, name + ".py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod
