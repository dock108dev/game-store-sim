// Opt-in workaround for hosted Simulator Metal failures during ANGLE's
// argument encoding. Only the Godot 4.6.2 Web export runs in this view.
// Link an original program per std140 interface, but only draw with an
// equivalent program using ordinary uniforms. Keep all geometry and lights.
// A WebKit WebGL call may cross into a separate GPU process. The 4.6.2
// renderer repeats these settings for each surface and CRT primitive.
// Only coalesce known identical values on this context. Divisors belong
// to the VAO, texture bindings to the active unit, ARRAY_BUFFER to neither.
(() => {
    const gl = WebGL2RenderingContext.prototype;
    const contexts = new WeakMap();
    function state(ctx) {
        let s = contexts.get(ctx);
        if (!s) {
            s = {textures: [], unit: 0, array: null, vao: null, divisors: new WeakMap()};
            contexts.set(ctx, s);
            ctx.canvas.addEventListener("webglcontextrestored", () => contexts.delete(ctx), {once: true});
        }
        return s;
    }
    const active = gl.activeTexture;
    gl.activeTexture = function (unit) {
        active.call(this, unit);
        state(this).unit = unit - this.TEXTURE0;
    };
    const texture = gl.bindTexture;
    gl.bindTexture = function (target, value) {
        if (target === this.TEXTURE_2D) {
            // WebIDL converts undefined to null. Reserve an empty slot for unknown state.
            value = value ?? null;
            const s = state(this);
            if (s.textures[s.unit] === value) return;
            s.textures[s.unit] = value;
        }
        texture.call(this, target, value);
    };
    const vertex = gl.bindVertexArray;
    gl.bindVertexArray = function (vao) {
        vertex.call(this, vao);
        state(this).vao = vao;
    };
    const divisor = gl.vertexAttribDivisor;
    gl.vertexAttribDivisor = function (index, step) {
        const s = state(this);
        const vao = s.vao || this;
        let values = s.divisors.get(vao);
        if (!values) {
            values = [];
            s.divisors.set(vao, values);
        }
        if (values[index] === step) return;
        divisor.call(this, index, step);
        values[index] = step;
    };
    const buffer = gl.bindBuffer;
    gl.bindBuffer = function (target, value) {
        if (target === this.ARRAY_BUFFER) {
            const s = state(this);
            if (s.array === value) return;
            s.array = value;
        }
        buffer.call(this, target, value);
    };
    // Deleting an active object changes the binding without another bind.
    for (const name of ["deleteTexture", "deleteVertexArray", "deleteBuffer"]) {
        const remove = gl[name];
        gl[name] = function (value) {
            remove.call(this, value);
            const s = state(this);
            if (name === "deleteTexture") s.textures.length = 0;
            if (name === "deleteBuffer" && s.array === value) s.array = null;
            if (name === "deleteVertexArray" && s.vao === value) s.vao = null;
        };
    }
})();

(() => {
    const gl = WebGL2RenderingContext.prototype;
    const programs = new WeakMap();
    const buffers = new WeakMap();
    const slots = new Map();
    let current, target;

    function wrap(name, fn) {
        const original = gl[name];
        gl[name] = function (...args) {
            try {
                return fn(this, original, ...args);
            } catch (error) {
                // An old picture can still be nonuniform after a shader fails.
                // Cancel input before letting WebKit show the recovery curtain.
                if (!window.replayDisplayLost) {
                    window.replayDisplayLost = true;
                    document.dispatchEvent(new Event("replaydisplaychange"));
                }
                throw error;
            }
        };
    }

    // The hosted Metal renderer returned black for the three RGB8 sheets.
    // Give each texel an explicit opaque channel, preserving every original
    // color and mip level. Godot uploads these sheets with unpack alignment 1.
    const sheets = new WeakSet();
    wrap("texImage2D", (ctx, upload, ...args) => {
        const [target, level, internal, width, height, border, format, type, data, offset = 0] = args;
        if (target !== ctx.TEXTURE_2D || internal !== ctx.RGB8 || format !== ctx.RGB ||
            type !== ctx.UNSIGNED_BYTE || !(data instanceof Uint8Array) ||
            width !== height || width !== (1254 >> level)) {
            return upload.call(ctx, ...args);
        }
        const texture = ctx.getParameter(ctx.TEXTURE_BINDING_2D);
        if (level === 0) sheets.add(texture);
        if (!sheets.has(texture)) return upload.call(ctx, ...args);
        const pixels = new Uint8Array(width * height * 4);
        if (offset + width * height * 3 > data.length) throw Error("Incomplete RGB sheet");
        for (let i = offset, j = 0; j < pixels.length; j += 4) {
            pixels[j] = data[i++];
            pixels[j + 1] = data[i++];
            pixels[j + 2] = data[i++];
            pixels[j + 3] = 255;
        }
        upload.call(ctx, target, level, ctx.RGBA8, width, height, border, ctx.RGBA, type, pixels);
    });

    // The shop has at most four fill lights, one spot and two directional
    // lights. The racing booths have three fills. Fit the active arrays in
    // regular uniform limits, with room for eight lights of each type.
    function convert(source, instances) {
        return source.replace(/#define (MAX_LIGHT_DATA_STRUCTS|MAX_GLOBAL_SHADER_UNIFORMS)\s+\d+/g, "#define $1 8")
            .replace(/layout\s*\(std140\)\s*uniform\s+(\w+)\s*\{([^}]+)\}\s*(\w*)\s*;/g,
                (_, name, fields, instance) => {
                    if (instance) {
                        instances.set(name, instance);
                        return `struct ${name} {${fields}}; uniform ${name} ${instance};`;
                    }
                    return fields.replace(/\/\/[^\n]*/g, "").replace(/(^|;)(\s*)(?=\w)/g, "$1$2uniform ");
                });
    }

    function reflect(ctx, program, index) {
        const indices = ctx.getActiveUniformBlockParameter(program, index, ctx.UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES);
        const offsets = ctx.getActiveUniforms(program, indices, ctx.UNIFORM_OFFSET);
        const fields = [];
        for (let i = 0; i < indices.length; ++i) {
            const {name: field, type, size} = ctx.getActiveUniform(program, indices[i]);
            if (/\[(?:[89]|\d{2,})\]/.test(field)) continue;
            fields.push({field, type, size, offset: offsets[i] / 4});
        }
        return fields;
    }

    function writer(ctx, loc, {type, size, offset}) {
        const scalar = {
            [ctx.FLOAT]: ["1fv", 1], [ctx.FLOAT_VEC2]: ["2fv", 2],
            [ctx.FLOAT_VEC3]: ["3fv", 3], [ctx.FLOAT_VEC4]: ["4fv", 4],
            [ctx.INT]: ["1iv", 1], [ctx.INT_VEC2]: ["2iv", 2],
            [ctx.BOOL]: ["1iv", 1], [ctx.UNSIGNED_INT]: ["1uiv", 1],
            [ctx.FLOAT_MAT4]: ["Matrix4fv", 16], [ctx.FLOAT_MAT3x4]: ["Matrix3x4fv", 12]
        };
        if (!scalar[type] || size !== 1) throw Error("Unsupported active shop uniform " + type + "/" + size);
        const [suffix, width] = scalar[type];
        const write = ctx["uniform" + suffix].bind(ctx, loc);
        const matrix = suffix.startsWith("Matrix");
        const view = suffix.includes("u") ? "u" : suffix.includes("i") ? "i" : "f";
        // Uniforms belong to this linked program. Rebinding a material or
        // changing one scene field need not resend every other field to WebKit.
        // Compare raw words so negative zero and all integer bits survive.
        const previous = new Uint32Array(width);
        let initialized = false;
        return (buffer, start) => {
            const first = start + offset;
            let i = 0;
            if (initialized) {
                while (i < width && previous[i] === buffer.u[first + i]) ++i;
                if (i === width) return;
            }
            if (matrix) write(false, buffer.f, first, width);
            else write(buffer[view], first, width);
            for (; i < width; ++i) previous[i] = buffer.u[first + i];
            initialized = true;
        };
    }

    // Godot varies lighting and instancing across shaders sharing the same
    // std140 layout. Match the block and struct declarations from both stages
    // and the uniforms actually linked after conversion. Only reuse offsets.
    // Locations, bindings and last uploaded values remain program-local.
    const interfaces = new Map();
    function interfaceFor(ctx, link, original, program, sources) {
        const declarations = sources.map(s => s.match(
            /layout\s*\(std140\)\s*uniform\s+\w+\s*\{[^}]+\}\s*\w*\s*;|struct\s+\w+\s*\{[^}]+\}\s*;|#define MAX_\w+\s+\d+/g));
        const active = [];
        const count = ctx.getProgramParameter(program, ctx.ACTIVE_UNIFORMS);
        for (let i = 0; i < count; ++i) {
            const {name, type, size} = ctx.getActiveUniform(program, i);
            active.push([name, type, size]);
        }
        // A preprocessor branch inside a declaration could change padding
        // without changing any of the final active names.
        const conditional = declarations.some(stage => stage?.some(s => /\{[^}]*#/.test(s)));
        const key = conditional ? null : JSON.stringify([declarations, active]);
        if (interfaces.has(key)) return interfaces.get(key);
        link.call(ctx, original);
        if (!ctx.getProgramParameter(original, ctx.LINK_STATUS)) throw Error(ctx.getProgramInfoLog(original));
        const blocks = [];
        const n = ctx.getProgramParameter(original, ctx.ACTIVE_UNIFORM_BLOCKS);
        for (let i = 0; i < n; ++i) {
            const name = ctx.getActiveUniformBlockName(original, i);
            blocks.push([name, reflect(ctx, original, i)]);
        }
        if (key) interfaces.set(key, blocks);
        return blocks;
    }

    wrap("linkProgram", (ctx, link, program) => {
        const stages = ctx.getAttachedShaders(program);
        const sources = stages.map(shader => ctx.getShaderSource(shader));
        // Do not transform the standalone shader controls.
        if (!sources.some(s => s.includes("ubo:"))) return link.call(ctx, program);
        const original = ctx.createProgram();
        const instances = new Map();
        for (const stage of stages) ctx.attachShader(original, stage);
        stages.forEach((stage, i) => {
            const replacement = ctx.createShader(ctx.getShaderParameter(stage, ctx.SHADER_TYPE));
            ctx.shaderSource(replacement, convert(sources[i], instances));
            ctx.compileShader(replacement);
            ctx.detachShader(program, stage);
            ctx.attachShader(program, replacement);
            ctx.deleteShader(replacement);
        });
        link.call(ctx, program);
        if (!ctx.getProgramParameter(program, ctx.LINK_STATUS)) throw Error(ctx.getProgramInfoLog(program));
        if (ctx.getProgramParameter(program, ctx.ACTIVE_UNIFORM_BLOCKS)) {
            throw Error("Simulator shader still contains a uniform block");
        }
        const blocks = [], byName = new Map();
        for (const [name, fields] of interfaceFor(ctx, link, original, program, sources)) {
            byName.set(name, blocks.length);
            const writers = [];
            for (const entry of fields) {
                const field = instances.has(name) ? entry.field.replace(name + ".", instances.get(name) + ".") : entry.field;
                const location = ctx.getUniformLocation(program, field);
                if (location) writers.push(writer(ctx, location, entry));
            }
            blocks.push({writers, binding: 0});
        }
        ctx.deleteProgram(original);
        programs.set(program, {blocks, byName, active: blocks.filter(block => block.writers.length),
            mesh: new Map()});
    });

    // Godot uploads these non-array mesh uniforms directly for every
    // surface, outside the block writers. Multiple locations for one
    // uniform share its last value only within the same linked program.
    const meshFields = new Set(["compressed_aabb_position", "compressed_aabb_size", "uv_scale",
        "model_flags", "layer_mask", "positional_shadow_index", "spot_light_index", "omni_light_count"]);
    const fields = new WeakMap();
    const locate = gl.getUniformLocation;
    gl.getUniformLocation = function (program, name) {
        const location = locate.call(this, program, name);
        const info = programs.get(program);
        if (location && info && meshFields.has(name)) {
            if (!info.mesh.has(name)) info.mesh.set(name, {});
            fields.set(location, info.mesh.get(name));
        }
        return location;
    };
    const uint = gl.uniform1ui;
    gl.uniform1ui = function (location, value) {
        const field = fields.get(location);
        if (field && field.value === value) return;
        uint.call(this, location, value);
        if (field) field.value = value;
    };
    for (const width of [3, 4]) {
        const name = "uniform" + width + "fv";
        const send = gl[name];
        gl[name] = function (location, data, first = 0, length = 0) {
            const field = fields.get(location);
            if (!field || (length || data.length - first) !== width) {
                if (field) field.value = undefined;
                return send.apply(this, arguments);
            }
            // Emscripten reuses the heap view. Copy components, never
            // retain a reference to mutable source data.
            const previous = field.value;
            let i = 0;
            if (previous) {
                while (i < width && Object.is(previous[i], data[first + i])) ++i;
                if (i === width) return;
            }
            send.call(this, location, data, first, length);
            const next = previous || (field.value = []);
            for (; i < width; ++i) next[i] = data[first + i];
        };
    }
    // The same GLSL types can also be written by the alternate setters.
    for (const name of ["uniform1uiv", "uniform3f", "uniform4f"]) {
        const send = gl[name];
        gl[name] = function (location, ...args) {
            const field = fields.get(location);
            if (field) field.value = undefined;
            send.call(this, location, ...args);
        };
    }

    wrap("getUniformBlockIndex", (ctx, call, program, name) => {
        const info = programs.get(program);
        return info ? (info.byName.get(name) ?? ctx.INVALID_INDEX) : call.call(ctx, program, name);
    });
    wrap("uniformBlockBinding", (ctx, call, program, index, slot) => {
        const info = programs.get(program);
        if (info) info.blocks[index].binding = slot;
        else call.call(ctx, program, index, slot);
    });
    wrap("useProgram", (ctx, call, program) => {
        current = programs.get(program);
        call.call(ctx, program);
    });
    wrap("bindBuffer", (ctx, call, kind, buffer) => {
        if (kind === ctx.UNIFORM_BUFFER) target = buffer;
        call.call(ctx, kind, buffer);
    });
    for (const name of ["bindBufferBase", "bindBufferRange"]) {
        wrap(name, (ctx, call, kind, index, buffer, ...range) => {
            if (kind === ctx.UNIFORM_BUFFER) {
                target = buffer;
                slots.set(index, {buffer, start: (range[0] || 0) / 4});
            }
            call.call(ctx, kind, index, buffer, ...range);
        });
    }

    // Mirror only uniform data written by the single-threaded Web template.
    // Emscripten passes a view of its whole heap plus a source offset/count.
    for (const name of ["bufferData", "bufferSubData"]) {
        wrap(name, (ctx, call, kind, ...args) => {
            if (kind === ctx.UNIFORM_BUFFER) {
                const allocate = name === "bufferData";
                const [data, skip = 0, length] = allocate ? [args[0], args[2], args[3]] : args.slice(1);
                const stride = data?.BYTES_PER_ELEMENT || 1;
                const bytes = ArrayBuffer.isView(data)
                    ? new Uint8Array(data.buffer, data.byteOffset + skip * stride,
                        length ? length * stride : data.byteLength - skip * stride)
                    : typeof data === "number" ? null : new Uint8Array(data);
                if (allocate) {
                    // These views live as long as the mirror, including across
                    // range bindings. A fresh allocation invalidates old draws.
                    const mirror = new Uint8Array(bytes ? bytes.length : data);
                    const words = Math.floor(mirror.byteLength / 4);
                    buffers.set(target, {data: mirror, version: 0,
                        f: new Float32Array(mirror.buffer, 0, words),
                        i: new Int32Array(mirror.buffer, 0, words),
                        u: new Uint32Array(mirror.buffer, 0, words)});
                }
                const state = buffers.get(target);
                if (bytes) state.data.set(bytes, allocate ? 0 : args[0]);
                state.version++;
            }
            call.call(ctx, kind, ...args);
        });
    }

    for (const name of ["drawArrays", "drawElements", "drawArraysInstanced", "drawElementsInstanced", "drawRangeElements"]) {
        wrap(name, (ctx, call, ...args) => {
            if (current) for (const block of current.active) {
                const slot = slots.get(block.binding);
                const buffer = slot && buffers.get(slot.buffer);
                if (!buffer || (block.start === slot.start && block.lastBuffer === buffer &&
                    block.version === buffer.version)) continue;
                for (const write of block.writers) write(buffer, slot.start);
                block.start = slot.start;
                block.lastBuffer = buffer;
                block.version = buffer.version;
            }
            call.call(ctx, ...args);
            if (current?.active.length && !window.replayUniformDraw) {
                window.replayUniformDraw = true;
                window.report?.("ordinary uniform draw verified");
            }
        });
    }
})();
