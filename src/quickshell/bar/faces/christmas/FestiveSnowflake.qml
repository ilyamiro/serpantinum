import QtQuick

Canvas {
    id: flk
    property real size: 5
    width: size
    height: size
    onSizeChanged: requestPaint()
    onPaint: {
        let ctx = getContext("2d");
        ctx.reset();
        let c = width / 2;
        ctx.lineCap = "round";
        for (let pass = 0; pass < 2; pass++) {
            ctx.lineWidth = pass === 0 ? Math.max(1.6, width * 0.22) : Math.max(0.8, width * 0.11);
            ctx.strokeStyle = pass === 0 ? Qt.rgba(0.55, 0.65, 0.8, 0.55) : "#fbfdff";
            for (let i = 0; i < 6; i++) {
                let ang = i * Math.PI / 3;
                let ca = Math.cos(ang), sa = Math.sin(ang);
                ctx.beginPath();
                ctx.moveTo(c, c);
                ctx.lineTo(c + ca * (c - 0.5), c + sa * (c - 0.5));
                let mx = c + ca * c * 0.58, my = c + sa * c * 0.58;
                for (let s = -1; s <= 1; s += 2) {
                    let ba = ang + s * 0.8;
                    ctx.moveTo(mx, my);
                    ctx.lineTo(mx + Math.cos(ba) * c * 0.38, my + Math.sin(ba) * c * 0.38);
                }
                ctx.stroke();
            }
        }
    }
}
