// SPDX-License-Identifier: MIT
// The first start's pages, for a 960x480 desktop: touch or keyboard. The answers
// go to setup, which has setup-apply carry them out.
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: root
    width: 960; height: 480
    color: "#15171c"
    property color ink: "#eceef2"
    property color dim: "#b3b8c2"
    property color line: "#4a4f5a"
    property color accent: "#9fc3f5"
    property int page: firstPage
    readonly property var layouts: JSON.parse(setup.layouts)
    readonly property var cities: JSON.parse(setup.cities)
    property string error: ""
    property string busy: ""            // the step that is running, which Continue waits for
    property string layout: "us"
    readonly property var languages: JSON.parse(setup.languages)
    property string language: setup.languageBefore
    readonly property var words: JSON.parse(setup.words(language))
    // A language may name the city that most of its speakers are in or near.
    readonly property var homeFirst: [...cities.filter(c => c.zone === words.zone), ...cities.filter(c => c.zone !== words.zone)]
    readonly property var ownFirst: {
        const own = languages.find(l => l.code === language).layout
        return language === "en" ? layouts : [...layouts.filter(l => l.code === own), ...layouts.filter(l => l.code !== own)]
    }
    property bool layoutChosen: false
    property bool kana: false           // how the Japanese keys are used
    // The words for what a page says; %1 and %2 are filled in.
    function t(english, one, two) { return (words[english] ?? english).replace("%1", one ?? "").replace("%2", two ?? "") }
    function speak(code) {
        language = code; setup.apply("language", code)
        const keys = languages.find(l => l.code === code).layout
        if (!layoutChosen && !layouts[0].before && layouts.some(l => l.code === keys)) { layout = keys; setup.apply("keyboard", keys) }
    }
    readonly property var layoutRow: layouts.find(l => l.code === layout) ?? layouts[0]
    readonly property bool twoAlphabets: layoutRow.groups.length === 2
    readonly property var keys: JSON.parse(setup.signs(layout))
    // The keyboard as it is: each key's number and width, and a name for those that are the same in
    // every layout.
    readonly property var keyboard: {
        const some = (from, to, width) => Array.from({ length: to - from + 1 }, (_, i) => [from + i, width])
        return [
            [[1, 44.5, "Esc"], ...some(2, 11, 44.5), [14, 48.5, "Del"]],
            [[0, 14, "Dot"], ...some(16, 25, 47.6), [28, 48, "Enter"]],
            [[15, 32, "Tab"], ...some(30, 38, 47.4), [40, 47.4], [28, 32, "Enter's lower half"]],
            [[42, 47.4, "Shift"], ...some(44, 50, 47.4), [52, 47.4], [103, 47.4, "Up"], [54, 47.4, "Shift"]],
            [[29, 47.4, "Ctrl"], [125, 47.4, "Fn"], [56, 47.4, "Alt"], [57, 201.6, "Space"], [51, 47.4], [105, 47.4, "Left"], [108, 47.4, "Down"], [106, 47.4, "Right"]]
        ]
    }
    // What is printed on those keys: the sign, its middle as a part of the key's width and height, its
    // size and its colour. Dim signs are only a print here, and known from the Cosmo alone.
    readonly property var printed: {
        const cosmo = setup.deviceShort === "Cosmo"
        const only = (...signs) => cosmo ? signs : []
        const arrow = (sign, fn) => [[sign, 0.5, 0.44, 16, ink], [fn, 0.5, 0.86, 10, accent]]
        return {
            "Esc": [["Esc", 0.5, 0.36, 13, ink], ...only(["On", 0.5, 0.64, 8, dim], ["Off", 0.5, 0.86, 8, dim])],
            "Del": [["Del", 0.5, 0.26, 13, ink], ["\u2190", 0.5, 0.55, 14, ink], ...only(["\uf69e", 0.5, 0.86, 9, dim])],
            "Dot": [["\u2022", 0.5, 0.48, 15, ink]],
            "Enter": [["Enter", 0.5, 0.42, 13, ink]],
            "Enter's lower half": only(["\ueb09", 0.5, 0.56, 10, dim], ["\uecf5", 0.5, 0.86, 10, dim]),
            "Tab": [["Tab", 0.5, 0.38, 13, ink], ["Caps", 0.5, 0.86, 9, accent]],
            "Shift": [["Shift", 0.5, 0.4, 13, ink]],
            "Ctrl": [["Ctrl", 0.5, 0.4, 13, ink]],
            "Fn": [["Fn", 0.5, 0.4, 13, ink], ...only(["\u25bd", 0.5, 0.72, 8, dim])],
            "Alt": cosmo ? [["\uec08", 0.5, 0.3, 17, ink], ["Alt", 0.5, 0.6, 10, ink]] : [["Alt", 0.5, 0.4, 13, ink]],
            "Space": [],
            "Up": arrow("\u25b3", "PgUp"), "Down": arrow("\u25bd", "PgDn"),
            "Left": arrow("\u25c1", "Home"), "Right": arrow("\u25b7", "End")
        }
    }
    property int pressed: 0             // the kernel's number of the key that is down, to light it up
    property var place: null            // the chosen row of setup.cities
    property string user: ""
    property bool keysDone: false
    property bool finishing: false

    readonly property var pages: [
        { icon: "", title: t("Welcome"), text: t("Arch Linux on your %1.", setup.device) },
        { icon: "", title: t("Keyboard"), text: t("Choose the one whose picture looks like your keys.") },
        { icon: "", title: t("Where you are"), text: t("This sets the clock, and the Wi-Fi rules of your country. If your city isn't listed, take the nearest one in your country.") },
        { icon: "", title: t("About you"), text: t("The password protects changes to your system. The desktop starts without asking for it.") },
        { icon: "", title: t("All set"), text: t("Join your Wi-Fi from the bar once the desktop is up. Ctrl+Alt+I shows every shortcut.") }
    ]

    function go(to) { error = ""; busy = ""; page = to }
    function next() {
        error = ""
        switch (page) {
        case 0: setup.apply("keys"); go(1); break
        case 1: go(2); break
        case 2:
            if (!place) { error = t("Choose a city."); return }
            busy = "zone"; setup.apply("zone", place.zone); break
        case 3:
            if (!/^[a-z_][a-z0-9_-]{0,31}$/.test(name.text)) { error = t("Use lower case letters, digits, _ or - for the name."); name.forceActiveFocus(); return }
            if (secret.text === "") { error = t("Enter a password."); secret.forceActiveFocus(); return }
            user = name.text; busy = "user"; setup.apply("user", user, secret.text); break
        case 4: finishing = true; finish(); break
        }
    }
    // The package keys are made while the pages are read; the desktop waits for them.
    function finish() { if (finishing && keysDone && busy === "") { busy = "finish"; setup.apply("finish", user) } }

    function choose(code) { layout = code; layoutChosen = true; setup.apply("keyboard", code); tryKeys.clear() }

    function settle() {
        if (page === 0 || page === 4) onward.forceActiveFocus()
        if (page === 1) tryKeys.forceActiveFocus()
        if (page === 2) search.forceActiveFocus()
        if (page === 3) name.forceActiveFocus()
    }
    onPageChanged: settle()
    Component.onCompleted: {
        // What Gemian used is chosen already; it is only a tap to change it.
        const before = layouts.find(l => l.before)
        if (before && before.code !== layout) choose(before.code)
        // The language too: the desktop would stay in English if nobody taps what is chosen already.
        if (language !== "en") speak(language)
        settle()
    }

    Connections {
        target: setup
        function onApplied(step, worked, text) {
            if (step === "keys") { root.keysDone = true; if (!worked) console.warn(text); root.finish(); return }
            if (step === "keyboard") { if (!worked) root.error = text; return }
            if (step !== root.busy) return
            root.busy = ""
            if (step === "finish" && worked) { setup.leave(); return }
            if (step === "finish") root.finishing = false
            if (!worked) { root.error = t(text) || t("That didn't work. Try again."); return }
            if (step === "zone") { setup.apply("country", root.place.code); root.go(3) }
            if (step === "user") root.go(4)
        }
    }

    component Push: AbstractButton {
        id: push
        property bool primary: false
        property bool chosen: false
        implicitHeight: 44
        implicitWidth: Math.max(96, label.implicitWidth + 36)
        opacity: enabled ? 1 : 0.5
        background: Rectangle {
            radius: 8
            color: push.primary ? root.accent : push.chosen ? "#24344a" : push.pressed ? "#2b2e35" : "transparent"
            border.color: push.activeFocus ? "#ffffff" : push.primary || push.chosen ? root.accent : root.line
            border.width: push.activeFocus ? 2 : 1
        }
        contentItem: Text {
            id: label
            text: push.text; color: push.primary ? "#10233c" : root.ink
            font.pixelSize: 16; font.bold: push.primary
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        }
        Keys.onReturnPressed: click()
    }
    component Field: TextField {
        id: field
        implicitHeight: 44
        Layout.fillWidth: true
        font.pixelSize: 16; color: root.ink; placeholderTextColor: "#8a909c"
        leftPadding: 14; rightPadding: 14; selectByMouse: true
        inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
        background: Rectangle { radius: 8; color: "#0f1115"; border.color: field.activeFocus ? root.accent : root.line; border.width: field.activeFocus ? 2 : 1 }
        onTextEdited: root.error = ""
        property bool goesOn: true
        onAccepted: if (goesOn && root.busy === "") root.next()
    }
    component Choice: ItemDelegate {
        id: choice
        property string icon_: ""
        property string note: ""
        property bool chosen: false
        width: ListView.view ? ListView.view.width - 14 : implicitWidth
        height: 46
        background: Rectangle {
            radius: 8
            color: choice.chosen ? "#24344a" : choice.pressed ? "#2b2e35" : "transparent"
            border.color: choice.ListView.isCurrentItem && choice.ListView.view.activeFocus ? "#ffffff" : choice.chosen ? root.accent : "#2b2e35"
        }
        contentItem: RowLayout {
            spacing: 12
            Text { text: choice.icon_; visible: text !== ""; font.family: "noctalia-tabler"; font.pixelSize: 20; color: root.accent }
            Text { text: choice.text; color: root.ink; font.pixelSize: 16; elide: Text.ElideRight; Layout.fillWidth: true }
            Text { text: choice.note; color: root.dim; font.pixelSize: 14 }
        }
        onClicked: root.error = ""
    }
    // A sign on a key, around its middle. Pictures are in the private range of the icon font, some with
    // a minus or a plus after them.
    component Sign: Row {
        id: sign
        property string text: ""
        property real across: 0.5
        property real down: 0.5
        property real size: 14
        property color ink: root.ink
        readonly property bool picture: text >= "\ue000" && text < "\uf900"
        visible: text !== ""
        x: parent.width * across - width / 2; y: parent.height * down - height / 2
        Text {
            text: sign.picture ? sign.text[0] : sign.text; color: sign.ink; font.pixelSize: sign.size
            font.family: sign.picture ? "noctalia-tabler" : Qt.application.font.family
        }
        Text { visible: text !== ""; text: sign.picture ? sign.text.slice(1) : ""; color: sign.ink; font.pixelSize: sign.size; anchors.verticalCenter: parent.verticalCenter }
    }
    // A key as it is printed: with two alphabets, a letter is at the upper left and the other alphabet's at
    // the lower right; other keys have the sign at the left, and the one with Shift above it. The one with
    // Fn is at the bottom, in blue. With one alphabet, all of them are in the middle.
    component KeyCap: Rectangle {
        id: cap
        property int code: 0
        property string name: ""        // for the keys that are the same in every layout
        readonly property var none: ["", "", "", ""]
        readonly property var groups: root.keys[code] ?? []
        readonly property var first: groups[0] ?? none
        readonly property var second: groups[1] ?? none
        readonly property bool letter: first[1] !== "" && first[0].toUpperCase() === first[1]
        readonly property bool other: second[0] !== "" && second[0] !== first[0]
        readonly property string otherShift: other && second[1] !== first[1] && second[1].toUpperCase() !== second[0].toUpperCase() ? second[1] : ""
        height: 50; radius: 6
        color: code && root.pressed === code ? "#3b5679" : "#0f1115"
        border.color: code && root.pressed === code ? root.accent : root.line
        Repeater {
            model: root.printed[cap.name] ?? []
            Sign { required property var modelData; text: modelData[0]; across: modelData[1]; down: modelData[2]; size: modelData[3]; ink: modelData[4] }
        }
        Sign {
            visible: cap.name === "" && text !== ""
            text: cap.letter ? cap.first[1] : cap.first[0]; size: 16
            across: cap.other ? 0.3 : 0.5; down: cap.letter ? cap.other ? 0.25 : 0.38 : 0.52
        }
        Sign { visible: cap.name === "" && !cap.letter && text !== ""; text: cap.first[1]; size: 12; across: cap.otherShift !== "" ? 0.3 : 0.5; down: 0.18 }
        Sign { visible: cap.name === "" && cap.other; text: cap.second[0].toUpperCase(); ink: "#e3c58a"; size: 15; across: 0.69; down: cap.letter ? 0.54 : 0.52 }
        Sign { visible: cap.name === "" && text !== ""; text: cap.otherShift; ink: "#e3c58a"; size: 12; across: 0.69; down: 0.2 }
        Row {       // the sign for speaking, on the space key
            visible: cap.name === "Space" && setup.deviceShort === "Cosmo"
            x: (parent.width - width) / 2; y: 43 - height / 2; spacing: 1
            Repeater {
                model: [2, 5, 8, 5, 8, 5, 2]
                Rectangle { required property int modelData; width: 1; height: modelData; color: root.dim; anchors.verticalCenter: parent.verticalCenter }
            }
        }
        Sign { text: cap.first[2] + (cap.first[3] !== "" ? " " + cap.first[3] : ""); ink: root.accent; size: text.length > 4 ? 8 : text.length > 1 ? 10 : 12; down: 0.85 }
    }
    component Choices: ListView {
        Layout.fillWidth: true; Layout.fillHeight: true
        clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds
        activeFocusOnTab: true
        Keys.onReturnPressed: if (currentItem) currentItem.click()
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
    }

    Rectangle {
        id: side
        width: 330; height: parent.height; color: "#1c1f26"
        ColumnLayout {
            anchors { fill: parent; margins: 28 }
            spacing: 10
            Text { text: root.pages[root.page].icon; font.family: "noctalia-tabler"; font.pixelSize: 40; color: root.accent; visible: root.page !== 1 }
            Text { text: root.pages[root.page].title; font.pixelSize: 28; font.bold: true; color: root.ink; Layout.topMargin: root.page === 1 ? 0 : 8 }
            Text { text: root.pages[root.page].text; font.pixelSize: 16; lineHeight: 1.35; color: root.dim; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            Choices {
                id: layoutList
                visible: root.page === 1
                Layout.topMargin: 4; Layout.bottomMargin: 6
                model: root.ownFirst
                delegate: Choice {
                    required property var modelData
                    text: root.t(modelData.name); chosen: root.layout === modelData.code
                    onClicked: { root.choose(modelData.code); tryKeys.forceActiveFocus() }
                }
            }
            Item { Layout.fillHeight: true; visible: root.page !== 1 }
            Row {
                spacing: 7
                Repeater {
                    model: root.pages.length
                    Rectangle { width: index === root.page ? 22 : 8; height: 8; radius: 4; color: index === root.page ? root.accent : root.line }
                }
            }
        }
    }

    ColumnLayout {
        anchors { left: side.right; right: parent.right; top: parent.top; bottom: parent.bottom; margins: 24 }
        spacing: 10

        StackLayout {
            currentIndex: root.page
            Layout.fillWidth: true; Layout.fillHeight: true

            ColumnLayout {
                spacing: 18
                RowLayout {
                    spacing: 8
                    Item { Layout.fillWidth: true }
                    Repeater {
                        model: root.languages
                        Push {
                            required property var modelData
                            text: modelData.name; chosen: root.language === modelData.code
                            onClicked: root.speak(modelData.code)
                        }
                    }
                }
                Item { Layout.fillHeight: true }
                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; color: root.ink; font.pixelSize: 18; lineHeight: 1.45
                    text: root.t("This is unfinished software, and you use it at your own risk. It has been tested on one %1. It can lose your data, stop working or damage your device. It comes with no warranty and no promise of support.", setup.deviceShort)
                }
                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; color: root.dim; font.pixelSize: 18; lineHeight: 1.45
                    text: root.t("Don't rely on it for calls, alarms or anything important.")
                }
                Item { Layout.fillHeight: true }
            }

            ColumnLayout {
                spacing: 10
                Column {
                    id: keyboardPicture
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: root.keyboard
                        Row {
                            id: keyRow
                            required property int index
                            x: index > 2 ? 11 : 0
                            required property var modelData
                            spacing: 4
                            Repeater {
                                model: keyRow.modelData
                                KeyCap { required property var modelData; code: modelData[0]; width: modelData[1]; name: modelData[2] ?? "" }
                            }
                        }
                    }
                }
                // Enter is one key, two rows high: this joins its halves.
                Item {
                    Layout.preferredHeight: 0
                    Rectangle {
                        x: 550; y: 97 - keyboardPicture.height - 10; width: 32; height: 18
                        color: root.pressed === 28 ? "#3b5679" : "#0f1115"
                        Rectangle { x: 31; width: 1; height: 18; color: root.pressed === 28 ? root.accent : root.line }
                        Sign { text: "\uea7c"; size: 15; across: 0.5; down: 0.2 }
                        Rectangle { y: 6; width: 1; height: 12; color: root.pressed === 28 ? root.accent : root.line }
                    }
                }
                Text {
                    Layout.fillWidth: true; Layout.fillHeight: true; wrapMode: Text.WordWrap; color: root.dim; font.pixelSize: 15; lineHeight: 1.2
                    verticalAlignment: Text.AlignVCenter; visible: root.layout !== "jp"
                    text: (root.twoAlphabets ? root.t("It starts with %1. Both Shift keys together change to %2 and back.", ...root.layoutRow.groups) + " " : "")
                        + root.t("On each key, Shift types the sign at the top and Fn the blue one.")
                }
                // The Japanese keys: how kana are typed, which the input method turns into kanji.
                RowLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8; visible: root.layout === "jp"
                    Text {
                        Layout.fillWidth: true; wrapMode: Text.WordWrap; color: root.dim; font.pixelSize: 15; lineHeight: 1.15
                        text: root.t("Fn with \u304b\u306a starts Japanese, Fn with \u82f1\u6570 ends it. Type it by:")
                    }
                    Repeater {
                        model: [["latin", root.t("Latin letters")], ["kana", root.t("The kana keys")]]
                        Push {
                            required property var modelData
                            implicitHeight: 40; font.pixelSize: 15
                            text: modelData[1]
                            chosen: root.kana === (modelData[0] === "kana")
                            onClicked: { root.kana = modelData[0] === "kana"; setup.apply("japanese", modelData[0]); tryKeys.forceActiveFocus() }
                        }
                    }
                }
                Field {
                    id: tryKeys
                    placeholderText: root.t("Try your keys here")
                    // Wayland's numbers are the kernel's plus 8.
                    Keys.onPressed: event => { root.pressed = event.nativeScanCode - 8; event.accepted = false }
                    Keys.onReleased: event => { root.pressed = 0; event.accepted = false }
                    onActiveFocusChanged: root.pressed = 0
                }
            }

            ColumnLayout {
                spacing: 12
                Field {
                    id: search
                    placeholderText: root.t("Search for a city or a country")
                    Keys.onDownPressed: { cityList.currentIndex = 0; cityList.forceActiveFocus() }
                    // Enter takes the first match, and once more goes on.
                    goesOn: false
                    onAccepted: {
                        if (root.place && cityList.model.some(c => c.zone === root.place.zone)) root.next()
                        else if (cityList.count > 0) root.place = cityList.model[0]
                    }
                    onTextChanged: {
                        const wanted = text.trim().toLowerCase()
                        cityList.model = root.homeFirst.filter(c => [c.city, c.country, root.t(c.city), root.t(c.country)].some(n => n.toLowerCase().startsWith(wanted)))
                        if (root.place && !cityList.model.some(c => c.zone === root.place.zone)) root.place = null
                    }
                }
                Choices {
                    id: cityList
                    model: root.homeFirst
                    delegate: Choice {
                        required property var modelData
                        icon_: ""; text: root.t(modelData.city); note: root.t(modelData.country)
                        chosen: root.place !== null && root.place.zone === modelData.zone
                        onClicked: root.place = modelData
                    }
                    Text { visible: cityList.count === 0; anchors.centerIn: parent; color: root.dim; font.pixelSize: 16; text: root.t("No match. Try your country's name.") }
                }
            }

            ColumnLayout {
                spacing: 8
                Item { Layout.fillHeight: true }
                Text {
                    // Such keys start with letters that a user name can't have.
                    visible: root.twoAlphabets && root.layoutRow.groups[1] === "English"
                    text: root.t("Both Shift keys together change to English letters."); color: root.ink; font.pixelSize: 15; Layout.bottomMargin: 10
                }
                Text { text: root.t("User name"); color: root.dim; font.pixelSize: 15 }
                Field { id: name; goesOn: false; maximumLength: 32; onAccepted: secret.forceActiveFocus() }
                Text { text: root.t("Password"); color: root.dim; font.pixelSize: 15; Layout.topMargin: 10 }
                RowLayout {
                    spacing: 8
                    Field { id: secret; echoMode: showSecret.checked ? TextInput.Normal : TextInput.Password }
                    Push { id: showSecret; checkable: true; text: root.t(checked ? "Hide" : "Show") }
                }
                Item { Layout.fillHeight: true }
            }

            ColumnLayout {
                spacing: 0
                Item { Layout.fillHeight: true }
                Repeater {
                    model: [["Open an app", "Side key, or Ctrl+Alt+Space"], ["Terminal", "Ctrl+Alt+T"], ["Close a window", "Ctrl+Alt+Q"],
                            ["Choose a Wi-Fi network", "Ctrl+Alt+N"], ["Type the symbols on the keys", "Fn"], ...JSON.parse(setup.starts)]
                    Item {
                        required property var modelData
                        Layout.fillWidth: true; implicitHeight: 46
                        Text { anchors.verticalCenter: parent.verticalCenter; text: root.t(modelData[0]); color: root.ink; font.pixelSize: 16 }
                        Text { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: root.t(modelData[1]); color: root.accent; font.pixelSize: 16 }
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#2b2e35" }
                    }
                }
                Item { Layout.fillHeight: true }
            }
        }

        Text { text: root.error; visible: text !== ""; color: "#ffb4ab"; font.pixelSize: 15; wrapMode: Text.WordWrap; Layout.fillWidth: true }

        RowLayout {
            spacing: 10
            Push {
                text: root.t(root.page === 0 ? "Switch off" : "Back")
                visible: root.page < 4
                enabled: root.busy === ""
                onClicked: root.page === 0 ? setup.switch_off() : root.go(root.page - 1)
            }
            Item { Layout.fillWidth: true }
            Push {
                id: onward
                primary: true
                enabled: root.busy === "" && !root.finishing
                text: root.t(root.finishing ? "Starting" : root.busy !== "" ? "One moment"
                    : ["Accept and continue", "Continue", "Continue", "Continue", "Start the desktop"][root.page])
                onClicked: root.next()
            }
        }
    }
}
