/* AgrOS's slideshow while it installs: its logo and name on a card with rounded corners, the leaves drawing themselves
   and going again as it works (LoadingLogo.qml), and below them a line at a time on what comes next, each for 15 s,
   round again (an install takes 10 to 30 minutes). The logo stays as it is under them all */
import QtQuick 2.15;
import calamares.slideshow 1.0;

Presentation
{
    id: presentation

    // (the page's own colour round the card: its corners show it)
    Rectangle {
        anchors.fill: parent
        color: "#121318"
    }

    LoadingLogo {
        anchors.fill: parent
    }

    Timer {
        interval: 15000
        running: presentation.activatedInCalamares
        repeat: true
        // (Presentation's own next stops at the last one)
        onTriggered: presentation.currentSlide = (presentation.currentSlide + 1) % presentation.slides.length
    }

    // One line below the logo, in the installer's font and the step bar's text colour
    component Line: Slide {
        id: slide

        property string say

        anchors.fill: parent

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height * 0.1
            width: parent.width * 0.8
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: slide.say
            color: "#e5e4f0"
            font.family: "Rubik"
            font.pixelSize: 17
        }
    }

    Line {
        say: "Your first login finishes setting up the apps: give it a few minutes, online."
    }
    Line {
        say: "Bring your accounts back from your pen drive: Restore accounts, after your first login."
    }
    Line {
        say: "Super opens the app menu."
    }
    Line {
        say: "Windows beside it? Press Esc as the computer starts, then pick it."
    }

    function onActivate() { presentation.currentSlide = 0; }
    function onLeave() { }
}
