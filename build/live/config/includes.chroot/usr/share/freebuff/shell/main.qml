// Freebuff OS v0.1 shell.
//
// The first frontend: a desktop background, a top panel with the product name,
// clock, date and launcher, and a launcher with Terminal and About. The session
// starts this shell before the terminal, so the terminal is above it.
//
// The shell is a normal frameless window the size of the screen. It is not a
// fullscreen window: KWin keeps fullscreen windows above normal ones, and the
// terminal must stay visible. WindowDoesNotAcceptFocus keeps the keyboard with
// the terminal.
import QtQuick
import QtQuick.Window
import QtQml

Window {
    id: root
    visible: true
    width: Screen.width > 0 ? Screen.width : 1024
    height: Screen.height > 0 ? Screen.height : 768
    x: 0
    y: 0
    color: "#0b1020"
    title: "Freebuff Shell"
    flags: Qt.WindowType.FramelessWindowHint | Qt.WindowType.WindowDoesNotAcceptFocus

    property bool launcherOpen: false
    property bool aboutOpen: false
    property var now: new Date()

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    // Background
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0b1020" }
            GradientStop { position: 0.55; color: "#101a33" }
            GradientStop { position: 1.0; color: "#16203c" }
        }
    }
    Rectangle {
        width: 520
        height: 520
        radius: 260
        x: -160
        y: -180
        color: "#1e2b52"
        opacity: 0.35
    }
    Rectangle {
        width: 420
        height: 420
        radius: 210
        x: parent.width - 260
        y: parent.height - 220
        color: "#24345f"
        opacity: 0.30
    }

    // Top panel
    Rectangle {
        id: panel
        anchors.top: parent.top
        width: parent.width
        height: 52
        color: "#0e1730"

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: "#2a3760"
        }

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12

            Rectangle {
                width: 30
                height: 30
                radius: 8
                color: "#4f7cff"
                Text {
                    anchors.centerIn: parent
                    text: "F"
                    color: "#ffffff"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 18
                    font.bold: true
                }
            }
            Text {
                text: "Freebuff OS"
                color: "#eef2ff"
                font.family: "DejaVu Sans"
                font.pixelSize: 20
                font.bold: true
                height: 30
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                text: "v0.1"
                color: "#8fa0c8"
                font.family: "DejaVu Sans"
                font.pixelSize: 13
                height: 30
                verticalAlignment: Text.AlignVCenter
            }
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 16

            Text {
                text: Qt.formatDate(root.now, "ddd d MMM")
                color: "#8fa0c8"
                font.family: "DejaVu Sans"
                font.pixelSize: 13
                height: 32
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                text: Qt.formatTime(root.now, "HH:mm")
                color: "#eef2ff"
                font.family: "DejaVu Sans"
                font.pixelSize: 16
                font.bold: true
                height: 32
                verticalAlignment: Text.AlignVCenter
            }
            Rectangle {
                id: appsButton
                width: 68
                height: 32
                radius: 9
                color: root.launcherOpen ? "#4f7cff" : "#1d2947"
                border.width: 1
                border.color: root.launcherOpen ? "#6f95ff" : "#2a3760"
                Text {
                    anchors.centerIn: parent
                    text: "Apps"
                    color: "#eef2ff"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 13
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.launcherOpen = !root.launcherOpen
                }
            }
        }
    }

    // Desktop card
    Column {
        anchors.centerIn: parent
        width: 460
        spacing: 12

        Text {
            width: parent.width
            text: "Freebuff OS"
            color: "#eef2ff"
            font.family: "DejaVu Sans"
            font.pixelSize: 46
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
        }
        Text {
            width: parent.width
            text: "v0.1 Proof"
            color: "#8fa0c8"
            font.family: "DejaVu Sans"
            font.pixelSize: 16
            horizontalAlignment: Text.AlignHCenter
        }
        Rectangle {
            width: parent.width
            height: 96
            radius: 16
            color: "#121a33"
            border.width: 1
            border.color: "#2a3760"
            Column {
                anchors.centerIn: parent
                width: parent.width - 40
                spacing: 6
                Text {
                    width: parent.width
                    text: "Welcome"
                    color: "#eef2ff"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 17
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                }
                Text {
                    width: parent.width
                    // The session starts foot after the shell is ready, so this
                    // states what the boot test proves: the terminal is there.
                    text: "The terminal starts by itself."
                    color: "#8fa0c8"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 13
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                }
            }
        }
    }

    // Launcher
    Item {
        id: launcherLayer
        anchors.fill: parent
        visible: root.launcherOpen

        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.45
            MouseArea {
                anchors.fill: parent
                onClicked: root.launcherOpen = false
            }
        }

        Rectangle {
            width: 480
            height: 280
            radius: 20
            color: "#121a33"
            border.width: 1
            border.color: "#2a3760"
            anchors.centerIn: parent

            Column {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 16

                Text {
                    text: "Applications"
                    color: "#eef2ff"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 19
                    font.bold: true
                }

                Row {
                    spacing: 16

                    Repeater {
                        model: [
                            { name: "Terminal", hint: "foot", action: "terminal" },
                            { name: "About", hint: "System info", action: "about" }
                        ]
                        delegate: Rectangle {
                            width: 130
                            height: 132
                            radius: 14
                            color: hover.hovered ? "#1d2947" : "#0f1730"
                            border.width: 1
                            border.color: "#2a3760"

                            Column {
                                anchors.centerIn: parent
                                width: 90
                                spacing: 8

                                Item {
                                    width: parent.width
                                    height: 44
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 44
                                        height: 44
                                        radius: 11
                                        color: "#4f7cff"
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.name.charAt(0)
                                            color: "#ffffff"
                                            font.family: "DejaVu Sans"
                                            font.pixelSize: 22
                                            font.bold: true
                                        }
                                    }
                                }
                                Text {
                                    width: parent.width
                                    text: modelData.name
                                    color: "#eef2ff"
                                    font.family: "DejaVu Sans"
                                    font.pixelSize: 14
                                    horizontalAlignment: Text.AlignHCenter
                                }
                                Text {
                                    width: parent.width
                                    text: modelData.hint
                                    color: "#8fa0c8"
                                    font.family: "DejaVu Sans"
                                    font.pixelSize: 11
                                    horizontalAlignment: Text.AlignHCenter
                                }
                            }

                            HoverHandler {
                                id: hover
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    root.launcherOpen = false
                                    if (modelData.action === "terminal") {
                                        shell.launch("terminal")
                                    } else {
                                        root.aboutOpen = true
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    text: "Click a tile to start it. Click outside to close."
                    color: "#6f7fa8"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 11
                }
            }
        }
    }

    // About
    Item {
        id: aboutLayer
        anchors.fill: parent
        visible: root.aboutOpen

        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.45
            MouseArea {
                anchors.fill: parent
                onClicked: root.aboutOpen = false
            }
        }

        Rectangle {
            width: 420
            height: 250
            radius: 20
            color: "#121a33"
            border.width: 1
            border.color: "#2a3760"
            anchors.centerIn: parent

            Column {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 8

                Text {
                    text: "Freebuff OS v0.1"
                    color: "#eef2ff"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 22
                    font.bold: true
                }
                Text {
                    text: "Debian 13 (trixie) base"
                    color: "#8fa0c8"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 13
                }
                Text {
                    text: "KWin 6.3 on Wayland"
                    color: "#8fa0c8"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 13
                }
                Text {
                    text: "Shell: Qt 6 / QML"
                    color: "#8fa0c8"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 13
                }
                Text {
                    width: parent.width
                    text: "This is a proof image. The full shell is not finished."
                    color: "#6f7fa8"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                }
                Rectangle {
                    width: 96
                    height: 32
                    radius: 9
                    color: "#1d2947"
                    border.width: 1
                    border.color: "#2a3760"
                    Text {
                        anchors.centerIn: parent
                        text: "Close"
                        color: "#eef2ff"
                        font.family: "DejaVu Sans"
                        font.pixelSize: 13
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.aboutOpen = false
                    }
                }
            }
        }
    }
}
