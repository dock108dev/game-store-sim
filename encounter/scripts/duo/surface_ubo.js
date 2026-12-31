// Run the same draw with ordinary uniforms and a uniform block, on
// separate launches so a GPU-process failure cannot mask the control.
const mode = useBlock ? "uniform block" : "ordinary uniform";
const canvas = document.getElementById("canvas");
const gl = canvas.getContext("webgl2");
const program = gl.createProgram();
let uploads = 0;
if (window.rebind) {
    const upload = gl.uniform4fv.bind(gl);
    gl.uniform4fv = (...args) => {
        ++uploads;
        upload(...args);
    };
}
function add(stage, code) {
    const shader = gl.createShader(stage);
    gl.shaderSource(shader, "#version 300 es\n" + code);
    gl.compileShader(shader);
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(shader));
    gl.attachShader(program, shader);
}
add(gl.VERTEX_SHADER, `
    ${useBlock ? "layout(std140) uniform Shape { vec4 size; vec4 shift; };" : "uniform vec4 size, shift;"}
    ${window.rebind ? "// ubo:0" : ""}
    void main() {
        vec2 point = vec2(gl_VertexID == 1 ? 3.0 : -1.0, gl_VertexID == 2 ? 3.0 : -1.0);
        gl_Position = vec4(point * size.xy + shift.xy, 0.0, 1.0);
    }`);
add(gl.FRAGMENT_SHADER, `
    precision highp float;
    out vec4 pixel;
    void main() { pixel = vec4(vec3(step(32.0, gl_FragCoord.x)), 1.0); }`);
gl.linkProgram(program);
if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(program));
gl.useProgram(program);
if (useBlock) {
    const buffer = gl.createBuffer();
    gl.bindBufferBase(gl.UNIFORM_BUFFER, 0, buffer);
    gl.uniformBlockBinding(program, gl.getUniformBlockIndex(program, "Shape"), 0);
    if (window.rebind) {
        // Keep the triangle offscreen until the last update. Reallocate
        // the same binding, change one field, then switch the byte range.
        gl.bufferData(gl.UNIFORM_BUFFER, new Float32Array(8), gl.STATIC_DRAW);
        gl.drawArrays(gl.TRIANGLES, 0, 3);
        const offset = Math.max(32, gl.getParameter(gl.UNIFORM_BUFFER_OFFSET_ALIGNMENT));
        const data = new Float32Array(offset / 4 + 8);
        data.set([1, 1, 1, 1, 3, 3, 0, 0]);
        data.set(data.subarray(0, 8), offset / 4);
        gl.bufferData(gl.UNIFORM_BUFFER, data, gl.STATIC_DRAW);
        gl.drawArrays(gl.TRIANGLES, 0, 3);
        if (uploads !== 4) throw Error("Uniform reallocation missed a field");
        gl.bindBufferRange(gl.UNIFORM_BUFFER, 0, buffer, offset, 32);
        gl.drawArrays(gl.TRIANGLES, 0, 3);
        gl.bufferSubData(gl.UNIFORM_BUFFER, offset + 16, new Float32Array([3, 0, 0]), 1, 2);
    } else {
        gl.bufferData(gl.UNIFORM_BUFFER, new Float32Array([1, 1, 1, 1, 0, 0, 0, 0]), gl.STATIC_DRAW);
    }
} else {
    gl.uniform4f(gl.getUniformLocation(program, "size"), 1, 1, 1, 1);
}
report(mode + " draw");
let verified = false;
function draw() {
    if (gl.isContextLost()) return;
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    if (!verified) {
        if (window.rebind && uploads !== 5) return report("FAIL uniform field uploads " + uploads);
        const rgba = new Uint8Array(4);
        for (const [x, shade] of [[16, 0], [48, 255]]) {
            gl.readPixels(x, 32, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, rgba);
            if (gl.getError() !== gl.NO_ERROR || rgba[3] !== 255 ||
                !rgba.slice(0, 3).every(channel => channel === shade))
                return report("FAIL " + mode + " pixels " + rgba);
        }
        verified = true;
        report(mode + " pixels verified");
    }
    requestAnimationFrame(draw);
}
draw();
window.shopReady = () => report((verified ? "PASS " : "FAIL ") + mode);
