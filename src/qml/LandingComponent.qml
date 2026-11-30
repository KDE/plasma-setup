// SPDX-FileCopyrightText: 2023 Devin Lin <devin@kde.org>
// SPDX-FileCopyrightText: 2026 Tiziano Gaia <ti.gaia@proton.me>
// SPDX-FileCopyrightText: 2026 Onat Ribar <onatribar@gmail.com>
//
// SPDX-License-Identifier: GPL-2.0-or-later

pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasmasetup.prepareutil as Prepare
import org.kde.plasmasetup

Item {
    id: root

    readonly property real scaleStart: 1.4
    readonly property real scaleLanding: 1.2
    readonly property real scaleSteps: 1

    property bool landingActive: true

    signal requestNextPage()

    readonly property list<string> welcomeGreetings:
        Prepare.PrepareUtil.welcomeGreetings(Kirigami.Settings.isMobile)
    property int greetingIndex: 0
    readonly property int greetingHoldDuration: Kirigami.Units.veryLongDuration * 12
    readonly property int greetingFadeDuration: Kirigami.Units.veryLongDuration * 3

    property real greetingOpacity: 1
    Behavior on greetingOpacity {
        NumberAnimation {
            duration: root.greetingFadeDuration
            easing.type: Easing.InOutQuad
        }
    }

    Timer {
        id: greetingRotationTimer
        interval: root.greetingHoldDuration + root.greetingFadeDuration
        repeat: true
        running: root.landingActive && Kirigami.Units.longDuration > 1 && root.welcomeGreetings.length > 1
        onTriggered: {
            root.greetingOpacity = 0;
            greetingFadeInTimer.restart();
        }
    }

    Timer {
        id: greetingFadeInTimer
        interval: root.greetingFadeDuration
        onTriggered: {
            root.greetingIndex = (root.greetingIndex + 1) % root.welcomeGreetings.length;
            root.greetingOpacity = 1;
        }
    }

    function activateLanding(): void {
        backgroundImage.scale = scaleLanding;
        contentOpacityAnim.to = 1;
        contentOpacityAnim.restart();

        button.forceActiveFocus(Qt.TabFocusReason);
    }

    property real contentOpacity: 0
    NumberAnimation on contentOpacity {
        id: contentOpacityAnim
        running: true
        duration: 1000
        to: 1

        // shorten animation after initial run
        onFinished: duration = 200
    }

    Image {
        id: backgroundImage
        anchors.fill: parent

        readonly property bool isLandscape: width >= height

        source: {
            const landscapeFile = "5120x2880.png";
            const portraitFile  = "1440x2960.png";

            const lightFolder = "wallpapers/Next/contents/images/";
            const darkFolder  = "wallpapers/Next/contents/images_dark/";
            const themedFolder = Prepare.PrepareUtil.usingDarkTheme ? darkFolder : lightFolder;

            function locate(file) {
                return StandardPaths.locate(StandardPaths.GenericDataLocation, themedFolder + file)
                    || StandardPaths.locate(StandardPaths.GenericDataLocation, lightFolder + file);
            }

            const primary = isLandscape ? landscapeFile : portraitFile;
            const secondary = isLandscape ? portraitFile : landscapeFile;

            return locate(primary) || locate(secondary) || "";
        }
        fillMode: Image.PreserveAspectCrop

        opacity: 0

        NumberAnimation on opacity {
            running: true
            duration: 400
            to: 1
            easing.type: Easing.InOutQuad
        }

        // zoom animation
        scale: scaleStart
        Component.onCompleted: scale = scaleLanding

        Behavior on scale {
            NumberAnimation {
                duration: 2000
                easing.type: Easing.OutExpo
            }
        }

        // darken image slightly
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.3)
        }
    }

    // split layout decisions into narrow vs short:
    // - isNarrow controls layout mode (desktop vs compact bottom bar)
    // - isShort only enables scrolling / tighter spacing, & keeps desktop layout if width is fine
    readonly property bool isNarrow: width < Kirigami.Units.gridUnit * 34
    readonly property bool isShort:  height < Kirigami.Units.gridUnit * 22
    readonly property bool isTight:  isNarrow || isShort

    ColumnLayout {
        anchors.fill: parent

        anchors.leftMargin:  root.isTight ? Kirigami.Units.gridUnit * 2 : Kirigami.Units.gridUnit * 4
        anchors.rightMargin: root.isTight ? Kirigami.Units.gridUnit * 2 : Kirigami.Units.gridUnit * 4
        anchors.bottomMargin: Kirigami.Units.gridUnit * 2
        spacing: Kirigami.Units.largeSpacing

        // spacers expand only on roomy screens to keep center content centered
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: !root.isTight
            Layout.preferredHeight: root.isTight ? Kirigami.Units.largeSpacing : 0
        }

        ColumnLayout {
            id: centerBlock

            enabled: root.landingActive

            opacity: root.contentOpacity

            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.largeSpacing

            // reserves the height of the tallest greeting, so the button below
            // doesn't jump around as greetings of different lengths rotate
            Item {
                id: greetingArea
                Layout.fillWidth: true
                Layout.preferredHeight: {
                    let tallest = greetingLabel.implicitHeight;
                    for (let i = 0; i < greetingSizer.count; i++) {
                        const sizer = greetingSizer.itemAt(i);
                        if (sizer) {
                            tallest = Math.max(tallest, sizer.implicitHeight);
                        }
                    }
                    return tallest;
                }

                // invisible copies of every greeting, only used for measuring
                Repeater {
                    id: greetingSizer
                    model: root.welcomeGreetings

                    Label {
                        required property string modelData

                        width: greetingArea.width
                        visible: false
                        text: modelData

                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        font: greetingLabel.font
                    }
                }

                Label {
                    id: greetingLabel
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom

                    opacity: root.greetingOpacity
                    text: root.welcomeGreetings[root.greetingIndex]

                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap

                    font.pointSize: 18
                    color: "white"
                }
            }

            Button {
                id: button
                Layout.alignment: Qt.AlignHCenter

                opacity: root.contentOpacity
                text: i18n("Begin Setup")
                icon.name: "plasma-symbolic"

                onClicked: {
                    backgroundImage.scale = scaleSteps;
                    contentOpacityAnim.to = 0;
                    contentOpacityAnim.restart();
                    root.requestNextPage()
                }

                Keys.onEnterPressed: clicked()
                Keys.onReturnPressed: clicked()
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: !root.isTight
            Layout.preferredHeight: root.isTight ? Kirigami.Units.largeSpacing : 0
        }

        // only switch to compact bottom bar when narrow, not merely short
        Item {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignBottom
            Layout.preferredHeight: root.isNarrow
                ? poweredBy.implicitHeight + Kirigami.Units.smallSpacing + sessionMenu.implicitHeight
                : Math.max(poweredBy.implicitHeight, sessionMenu.implicitHeight)

            Kirigami.Heading {
                id: poweredBy

                opacity: root.contentOpacity
                width: parent.width
                y: root.isNarrow ? 0 : (parent.height - height) / 2

                text: i18nc("%1 is the distro name", "Powered by<br/><b>%1</b>", InitialStartUtil.distroName)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap

                level: 5
                color: "white"
            }

            SessionMenu {
                id: sessionMenu
                x: root.isNarrow ? (parent.width - width) / 2 : parent.width - width
                y: root.isNarrow ? poweredBy.height + Kirigami.Units.smallSpacing : (parent.height - height) / 2
            }
        }
    }
}
