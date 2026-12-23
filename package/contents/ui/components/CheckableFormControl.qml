import QtQuick
import QtQuick.Controls

Row {
    property alias checked: checkBox.checked
    default property alias contentData: content.data
    signal toggled() // by the user only

    CheckBox {
        id: checkBox
        anchors.verticalCenter: parent.verticalCenter
        onToggled: parent.toggled()
    }

    Row {
        id: content
        enabled: checkBox.checked
    }
}