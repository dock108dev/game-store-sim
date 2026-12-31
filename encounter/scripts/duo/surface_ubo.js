// Same small two-tone canvas as the clear-only control. Use a real draw
// with a uniform block to isolate the Metal argument encoder from Godot.
const canvas = document.getElementById("canvas");
const gl = canvas.getContext("webgl2");
const program = gl.createProgram();
function add(stage, code) {
    const shader = gl.createShader(stage);
    gl.shaderSource(shader, "#version 300 es\n" + code);
    gl.compileShader(shader);
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(shader));
    gl.attachShader(program, shader);
}
add(gl.VERTEX_SHADER, `
    layout(std140) uniform Shape { vec4 size; };
    void main() {
        vec2 point = vec2(gl_VertexID == 1 ? 3.0 : -1.0, gl_VertexID == 2 ? 3.0 : -1.0);
        gl_Position = vec4(point * size.xy, 0.0, 1.0);
    }`);
add(gl.FRAGMENT_SHADER, `
    precision highp float;
    out vec4 pixel;
    void main() { pixel = vec4(vec3(step(32.0, gl_FragCoord.x)), 1.0); }`);
gl.linkProgram(program);
if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(program));
gl.useProgram(program);
const buffer = gl.createBuffer();
gl.bindBufferBase(gl.UNIFORM_BUFFER, 0, buffer);
gl.bufferData(gl.UNIFORM_BUFFER, new Float32Array([1, 1, 1, 1]), gl.STATIC_DRAW);
gl.uniformBlockBinding(program, gl.getUniformBlockIndex(program, "Shape"), 0);
report("uniform block draw");
function draw() {
    if (gl.isContextLost()) return;
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    requestAnimationFrame(draw);
}
draw();
window.shopReady = () => report("PASS uniform block");
