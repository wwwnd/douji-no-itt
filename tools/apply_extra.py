#!/usr/bin/env python3
"""このゲームだけの足し(tools/apply_config.py が呼ぶ)。
ブラウザ版(Web)の書き出しのプリセットを、export_presets.cfg の終わりに足す(apply_config.py が毎回書き直すので、ここで持つ)。
書き出し:godot --headless --path game --export-release "Web" ../build/web/index.html
"""


def extra_presets(c):
    """export_presets.cfg の終わりに足す字(apply_config.py が使う)"""
    return '''
[preset.4]

name="Web"
platform="Web"
runnable=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path="../build/web/index.html"

[preset.4.options]

custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
'''


def apply(c, check):
    return []
