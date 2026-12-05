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
            text: "Tezcaros Linux wordt geinstalleerd."
        }
    }
    Slide {
        Rectangle { anchors.fill: parent; color: "#0E1018" }
        Text {
            anchors.centerIn: parent; width: parent.width * 0.8; wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter; color: "#E6E8F0"; font.pixelSize: 20
            text: "Je schijf wordt versleuteld met LUKS2. Zonder je wachtwoord kan niemand je bestanden lezen, ook niet als je laptop gestolen wordt."
        }
    }
    Slide {
        Rectangle { anchors.fill: parent; color: "#0E1018" }
        Text {
            anchors.centerIn: parent; width: parent.width * 0.8; wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter; color: "#E6E8F0"; font.pixelSize: 20
            text: "Na de eerste login start de welkom setup voor je FIDO2 sleutel, VSCodium en back-ups. Daarna: tz check"
        }
    }

    function onActivate() { presentation.currentSlide = 0; }
    function onLeave() { }
}
