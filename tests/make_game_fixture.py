#!/usr/bin/env python3
"""Arborescence factice « jeu » : faux module Lua + fausses DataTables (écrites pour ce dépôt).
Usage : make_game_fixture.py dossier_sortie   (puis : repak pack --version V11 dossier fake_game.pak)"""
import os, struct, subprocess, sys

root = sys.argv[1]
T = os.path.join(root, "Game/Content/Nicola/Data/DataTable")
os.makedirs(T, exist_ok=True)
B = os.path.join(root, "Game/Content/LuaScriptBin/Src/Nicola_Handling/Battle")
os.makedirs(B, exist_ok=True)
here = os.path.dirname(os.path.abspath(__file__))
subprocess.check_call(["luac5.1", "-o", os.path.join(B, "BattlePlayerAIModule.lub"), os.path.join(here, "fixtures/fake_module.lua")])

def fstr(s):
    b = s.encode("latin1") + b"\0"
    return struct.pack("<i", len(b)) + b

def fstr16(s):
    b = (s + "\0").encode("utf-16le")
    return struct.pack("<i", -(len(b) // 2)) + b

def make_table(path, rows):
    """rows : {clé: [(champ, type, valeur[, enum])]}"""
    names = []
    def n(s):
        if s not in names: names.append(s)
        return names.index(s)
    def fname(s): return struct.pack("<ii", n(s), 0)
    def prop(name, typ, val, enum=None):
        if typ == "StrProperty":
            payload = fstr(val)
        else:
            payload = fname(val)
        head = fname(name) + fname(typ) + struct.pack("<ii", len(payload), 0)
        if typ == "EnumProperty": head += fname(enum)
        return head + b"\0" + payload
    n("None")
    body = fname("None") + struct.pack("<i", 0) + struct.pack("<i", len(rows))
    for key, props in rows.items():
        body += fname(key)
        for p in props: body += prop(*p)
        body += fname("None")
    hdr = struct.pack("<I", 0x9E2A83C1) + struct.pack("<i", -7) + struct.pack("<iii", 0, 0, 0)
    hdr += struct.pack("<ii", 0, 0) + fstr("None") + struct.pack("<I", 0)
    off = len(hdr) + 8
    table = b"".join(fstr(s) + b"\0\0\0\0" for s in names)
    open(path + ".uasset", "wb").write(hdr + struct.pack("<ii", len(names), off) + table)
    open(path + ".uexp", "wb").write(body)

def magic(user, text):
    return [("SkillUser", "EnumProperty", user, "ESkillUser"), ("NameTextId", "StrProperty", text)]

make_table(os.path.join(T, "GOP_Magic"), {
    "MAGIC_ATTACK_MAGIC_BAGI": magic("ESkillUser::PLAYER", "Txt_Magic_Name_Bagi"),
    "MAGIC_MONSTER_SKILL_BR_GROUP_BAGI": magic("ESkillUser::PLAYER", "Txt_Magic_Name_Bagi"),
    "MAGIC_SUPPORT_MAGIC_MANUSA": magic("ESkillUser::PLAYER", "Txt_Magic_Name_Manusa"),
    "MAGIC_SUPPORT_ITEM_MANUSA": magic("ESkillUser::PLAYER", "Txt_Magic_Name_Manusa"),
    "MAGIC_ATTACK_MAGIC_ENEMYONLY": magic("ESkillUser::ENEMY", "Txt_Magic_Name_Enemy"),
    "MAGIC_PLAY_FALL": magic("ESkillUser::PLAYER", "Txt_Magic_Name_Absent"),
})
def noun(text):
    return [("SinglarNoun_M", "StrProperty", text), ("ListNoun_M", "StrProperty", text)]
make_table(os.path.join(T, "GOP_Text_Noun_TEST"), {
    "TEXT_NOUN_TEST_Magic_Name_Bagi": noun("Tornade"),
    "TEXT_NOUN_TEST_Magic_Name_Manusa": noun("Illusion"),
    "TEXT_NOUN_TEST_Magic_Name_Enemy": noun("Ennemi"),
})

def make_richtext(path):
    names = []
    def n(x):
        if x not in names: names.append(x)
        return names.index(x)
    def fname(x): return struct.pack("<ii", n(x), 0)
    def sprop(name, struct_name, payload):
        return fname(name) + fname("StructProperty") + struct.pack("<ii", len(payload), 0) + fname(struct_name) + b"\0" * 16 + b"\0" + payload
    def row(rgb):
        color = sprop("SpecifiedColor", "LinearColor", struct.pack("<4f", *rgb))
        rule = fname("ColorUseRule") + fname("ByteProperty") + struct.pack("<ii", 8, 0) + fname("ESlateColorStylingMode") + b"\0" + fname("ESlateColorStylingMode::UseColor_Specified")
        slate = sprop("ColorAndOpacity", "SlateColor", color + rule + fname("None"))
        shadow = sprop("ShadowColorAndOpacity", "LinearColor", struct.pack("<4f", 0, 0, 0, 1))
        style = sprop("TextStyle", "TextBlockStyle", slate + shadow + fname("None"))
        return style + fname("None")
    n("None")
    body = fname("None") + struct.pack("<i", 0) + struct.pack("<i", 3)
    for key in ("Default", "b", "i"):
        body += fname(key) + row((1.0, 1.0, 1.0, 1.0))
    hdr = struct.pack("<I", 0x9E2A83C1) + struct.pack("<i", -7) + struct.pack("<iii", 0, 0, 0)
    hdr += struct.pack("<ii", 0, 0) + fstr("None") + struct.pack("<I", 0)
    off = len(hdr) + 8
    table = b"".join(fstr(x) + b"\0\0\0\0" for x in names)
    open(path + ".uasset", "wb").write(hdr + struct.pack("<ii", len(names), off) + table)
    open(path + ".uexp", "wb").write(body)

R = os.path.join(root, "Game/Content/Nicola/Data/RichText")
os.makedirs(R, exist_ok=True)
make_richtext(os.path.join(R, "RichTextStyleFieldItem"))
print("jeu factice dans", root)
