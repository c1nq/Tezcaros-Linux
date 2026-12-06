import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation {
    id: presentation

    function nextSlide() { presentation.goToNextSlide(); }

    Timer {
        id: advanceTimer
        interval: 9000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: nextSlide()
    }

    Slide {
        Rectangle { anchors.fill: parent; color: "#0E1018" }
        Image { id: logo1; source: "logo.png"; width: 128; height: 128; anchors.centerIn: parent; anchors.verticalCenterOffset: -60 }
        Text {
            anchors.top: logo1.bottom; anchors.topMargin: 24; anchors.horizontalCenter: parent.horizontalCenter
            color: "#E6E8F0"; font.pixelSize: 22
            text: "Installing Tezcaros Linux."
        }
    }
    Slide {
        Rectangle { anchors.fill: parent; color: "#0E1018" }
        Text {
            anchors.centerIn: parent; width: parent.width * 0.8; wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter; color: "#E6E8F0"; font.pixelSize: 20
            text: "Your disk is encrypted with LUKS2. Without your passphrase nobody can read your files, not even when your laptop gets stolen."
        }
    }
    Slide {
        Rectangle { anchors.fill: parent; color: "#0E1018" }
        Text {
            anchors.centerIn: parent; width: parent.width * 0.8; wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter; color: "#E6E8F0"; font.pixelSize: 20
            text: "After the first login the welcome setup helps you with your FIDO2 key, VSCodium and backups. Then run: tz check"
        }
    }

    function onActivate() { presentation.currentSlide = 0; }
    function onLeave() { }
}
