// SPDX-License-Identifier: MIT
// The Japanese keys of the Gemini PDA and the Cosmo Communicator for Mozc, as an addon of fcitx5.
//
// These keyboards have fewer keys than a Japanese desktop keyboard, so some kana are on other keys, or
// under Fn. Mozc knows the kana of a desktop keyboard only, by the ASCII character of each key. While
// Mozc takes kana, this gives it the character of the desktop key with the kana that is printed here.
// A sign typed with Fn is no kana: it finishes what is being converted, and is typed as it is.
#include <fcitx-utils/handlertable.h>
#include <fcitx-utils/key.h>
#include <fcitx-utils/utf8.h>
#include <fcitx/addonfactory.h>
#include <fcitx/addoninstance.h>
#include <fcitx/addonmanager.h>
#include <fcitx/event.h>
#include <fcitx/inputcontext.h>
#include <fcitx/inputmethodentry.h>
#include <fcitx/inputpanel.h>
#include <fcitx/instance.h>

#include <cstdint>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <memory>
#include <string>
#include <unordered_map>

namespace {

struct Kana {
    char ascii;       // the desktop key's character, for Mozc's table of Japanese keyboards
    bool shift;
    const char *text; // the kana, to type it where Mozc takes Latin letters
};

const std::unordered_map<uint32_t, Kana> &printed() {
    static const std::unordered_map<uint32_t, Kana> keys{
        {FcitxKey_colon, {';', false, "れ"}},          {FcitxKey_asterisk, {']', false, "む"}},
        {FcitxKey_L, {':', false, "け"}},              {FcitxKey_O, {'[', true, "「"}},
        {FcitxKey_P, {']', true, "」"}},               {FcitxKey_M, {'/', true, "・"}},
        {FcitxKey_plus, {'.', true, "。"}},            {FcitxKey_minus, {',', true, "、"}},
        {FcitxKey_asciitilde, {'0', true, "を"}},      {FcitxKey_kana_HO, {'-', false, "ほ"}},
        {FcitxKey_kana_HE, {'^', false, "へ"}},        {FcitxKey_prolongedsound, {'|', false, "ー"}},
        {FcitxKey_voicedsound, {'@', false, "゛"}},    {FcitxKey_semivoicedsound, {'[', false, "゜"}},
        {FcitxKey_kana_ME, {'/', false, "め"}},        {FcitxKey_kana_RO, {'_', false, "ろ"}},
    };
    return keys;
}

// Whether Mozc's own settings say kana: field 40 of its Config message is 1. The file is read again
// when it changes. Unknown or missing means Latin letters, as in Mozc.
class Method {
public:
    bool kana() {
        std::error_code error;
        const auto time = std::filesystem::last_write_time(path(), error);
        if (error) {
            return false;
        }
        if (!read_ || time != time_) {
            read_ = true;
            time_ = time;
            kana_ = parse();
        }
        return kana_;
    }

private:
    static const std::filesystem::path &path() {
        static const std::filesystem::path file = [] {
            const char *config = std::getenv("XDG_CONFIG_HOME");
            const char *home = std::getenv("HOME");
            return (config && *config ? std::filesystem::path(config)
                                      : std::filesystem::path(home ? home : "/") / ".config") /
                   "mozc" / "config1.db";
        }();
        return file;
    }

    static bool parse() {
        std::ifstream file(path(), std::ios::binary);
        const std::string data{std::istreambuf_iterator<char>(file), {}};
        size_t at = 0;
        bool found = false;
        const auto number = [&](uint64_t &value) {
            value = 0;
            for (int shift = 0; shift < 64 && at < data.size(); shift += 7) {
                const auto byte = static_cast<unsigned char>(data[at++]);
                value |= static_cast<uint64_t>(byte & 0x7f) << shift;
                if (!(byte & 0x80)) {
                    return true;
                }
            }
            return false;
        };
        uint64_t tag, value;
        while (at < data.size() && number(tag)) {
            switch (tag & 7) {
            case 0:
                if (!number(value)) {
                    return found;
                }
                if (tag >> 3 == 40) {
                    found = value == 1;
                }
                break;
            case 1: at += 8; break;
            case 2:
                if (!number(value) || value > data.size() - at) {
                    return found;
                }
                at += value;
                break;
            case 5: at += 4; break;
            default: return found;
            }
        }
        return found;
    }

    bool read_ = false, kana_ = false;
    std::filesystem::file_time_type time_;
};

class GeminiKana : public fcitx::AddonInstance {
public:
    explicit GeminiKana(fcitx::Instance *instance) : instance_(instance) {
        handler_ = instance->watchEvent(fcitx::EventType::InputContextKeyEvent,
                                        fcitx::EventWatcherPhase::PreInputMethod,
                                        [this](fcitx::Event &event) { key(static_cast<fcitx::KeyEvent &>(event)); });
    }

private:
    void key(fcitx::KeyEvent &event) {
        auto *context = event.inputContext();
        const auto *method = instance_->inputMethodEntry(context);
        const fcitx::Key raw = event.rawKey();
        if (finishing_ || event.filtered() || !method || method->uniqueName() != "mozc" ||
            raw.states().testAny(fcitx::KeyStates{fcitx::KeyState::Ctrl, fcitx::KeyState::Alt, fcitx::KeyState::Super})) {
            return;
        }
        const auto found = printed().find(raw.sym());
        const bool fn = raw.states().test(fcitx::KeyState::Mod5);
        const bool kana = method_.kana();
        if (found != printed().end() && (kana || fn)) {
            if (kana) {
                auto states = raw.states();
                states = found->second.shift ? states | fcitx::KeyState::Shift : states.unset(fcitx::KeyState::Shift);
                event.setRawKey(fcitx::Key(static_cast<fcitx::KeySym>(found->second.ascii), states, raw.code()));
            } else if (raw.sym() == FcitxKey_prolongedsound) {      // Mozc has the hyphen for it
                event.setRawKey(fcitx::Key(FcitxKey_minus, raw.states(), raw.code()));
            } else if (raw.isKeyPad() || !fn) {
                return;
            } else {
                type(event, found->second.text);
            }
            return;
        }
        if (kana && fn && (raw.isSimple() || raw.sym() == FcitxKey_yen)) {
            type(event, fcitx::Key::keySymToUTF8(raw.sym()));
        }
    }

    void type(fcitx::KeyEvent &event, const std::string &text) {
        event.filterAndAccept();
        if (event.isRelease()) {
            return;
        }
        auto *context = event.inputContext();
        const auto &panel = context->inputPanel();
        if (!panel.clientPreedit().empty() || !panel.preedit().empty()) {
            finishing_ = true;
            for (const bool release : {false, true}) {
                fcitx::KeyEvent enter(context, fcitx::Key(FcitxKey_Return), release);
                context->keyEvent(enter);
            }
            finishing_ = false;
        }
        context->commitString(text);
    }

    fcitx::Instance *instance_;
    std::unique_ptr<fcitx::HandlerTableEntry<fcitx::EventHandler>> handler_;
    Method method_;
    bool finishing_ = false;
};

class Factory : public fcitx::AddonFactory {
    fcitx::AddonInstance *create(fcitx::AddonManager *manager) override { return new GeminiKana(manager->instance()); }
};

} // namespace

FCITX_ADDON_FACTORY(Factory)
