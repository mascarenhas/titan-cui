// titan-cui browser tests: host-side WebGL instrumentation (test-only).
//
// tests/browser/page.mjs imports this as `cfg.preload` before it mounts or
// composes anything, so the prototype methods wrapped here are the ones the
// reflection manifests pin and the pointer sinks capture. `cfg.gl` selects:
//
//   track        count live WebGL objects per kind from the host's side:
//                window.__gl.live.{texture,buffer,program,shader,vao} and
//                window.__gl.created.texture (every successful createTexture)
//   refuse       window.__gl.refuse = n makes the next n createTexture calls
//                return null (an allocation the host refuses);
//                window.__gl.refuseKind = { kind, skip } refuses the create of
//                that kind after `skip` successful ones (once)
//   maxTexture   getParameter(MAX_TEXTURE_SIZE) reports this instead of the
//                real limit (window.__gl.realMaxTexture), so a texture between
//                the two passes the presenter's check and GL itself refuses it
//   failSub      while window.__gl.failSub is true, texSubImage2D throws
//   stream       record each presentation separately from texture work, then
//                throw on the fourth frame's index upload
//   noWebGL2     a browser without WebGL2: no WebGL2RenderingContext or
//                WebGLRenderingContext global, and getContext("webgl2" |
//                "webgl" | "experimental-webgl") returns null
//   hostState    every WebGL2 context is created with antialias, and gets a
//                sampler object with a mipmapping minification filter bound
//                on unit 0 plus SAMPLE_COVERAGE enabled with coverage 0
//                (window.__gl.sampler)

export default function install(cfg) {
  const opts = cfg.gl ?? {};
  const gl = { live: {}, created: { texture: 0 }, refuse: 0, refuseKind: null, failSub: false, realMaxTexture: 0,
               sampler: null };
  window.__gl = gl;

  if (opts.noWebGL2) {
    const getContext = HTMLCanvasElement.prototype.getContext;
    HTMLCanvasElement.prototype.getContext = function (kind, ...rest) {
      if (kind === "webgl2" || kind === "webgl" || kind === "experimental-webgl") return null;
      return getContext.call(this, kind, ...rest);
    };
    delete globalThis.WebGL2RenderingContext;
    delete globalThis.WebGLRenderingContext;
    return;
  }

  const proto = WebGL2RenderingContext.prototype;
  if (opts.stream) {
    gl.frames = [];
    let frame;
    const { viewport, useProgram, bufferData, getError, drawElements } = proto;
    proto.viewport = function (...args) {
      frame = { vertices: [], indices: [], polls: 0, draws: 0 };
      gl.frames.push(frame);
      return viewport.apply(this, args);
    };
    proto.useProgram = function (program) {
      if (program === null) frame = undefined;
      return useProgram.call(this, program);
    };
    proto.bufferData = function (target, bytes, usage) {
      if (frame && usage === this.STREAM_DRAW) {
        if (target === this.ARRAY_BUFFER) frame.vertices.push(bytes.byteLength);
        if (target === this.ELEMENT_ARRAY_BUFFER) {
          frame.indices.push(bytes.byteLength);
          if (gl.frames.length === 4) throw new Error("test host: bufferData refused");
        }
      }
      return bufferData.apply(this, arguments);
    };
    proto.getError = function () {
      if (frame) frame.polls++;
      return getError.call(this);
    };
    proto.drawElements = function (...args) {
      if (frame) frame.draws++;
      return drawElements.apply(this, args);
    };
  }
  if (opts.track) {
    const kinds = [
      ["texture", "createTexture", "deleteTexture"], ["buffer", "createBuffer", "deleteBuffer"],
      ["program", "createProgram", "deleteProgram"], ["shader", "createShader", "deleteShader"],
      ["vao", "createVertexArray", "deleteVertexArray"],
    ];
    for (const [kind, create, remove] of kinds) {
      const live = new Set();
      Object.defineProperty(gl.live, kind, { enumerable: true, get: () => live.size });
      const realCreate = proto[create], realDelete = proto[remove];
      proto[create] = function (...args) {
        if (kind === "texture" && gl.refuse > 0) { gl.refuse--; return null; }
        if (gl.refuseKind && gl.refuseKind.kind === kind) {
          if (gl.refuseKind.skip > 0) gl.refuseKind.skip--;
          else { gl.refuseKind = null; return null; }
        }
        const object = realCreate.apply(this, args);
        if (object) {
          live.add(object);
          if (kind === "texture") gl.created.texture++;
        }
        return object;
      };
      proto[remove] = function (object) {
        if (object) live.delete(object);
        return realDelete.call(this, object);
      };
    }
  }
  if (opts.maxTexture) {
    const getParameter = proto.getParameter;
    proto.getParameter = function (pname) {
      const value = getParameter.call(this, pname);
      if (pname === this.MAX_TEXTURE_SIZE) {
        gl.realMaxTexture = value;
        return opts.maxTexture;
      }
      return value;
    };
  }
  if (opts.failSub) {
    const texSubImage2D = proto.texSubImage2D;
    proto.texSubImage2D = function (...args) {
      if (gl.failSub) throw new Error("test host: texSubImage2D refused");
      return texSubImage2D.apply(this, args);
    };
  }
  if (opts.hostState) {
    const getContext = HTMLCanvasElement.prototype.getContext;
    HTMLCanvasElement.prototype.getContext = function (kind, attributes) {
      if (kind !== "webgl2") return getContext.call(this, kind, attributes);
      const context = getContext.call(this, kind, { ...(attributes ?? {}), antialias: true });
      if (context) {
        const sampler = context.createSampler();
        context.samplerParameteri(sampler, context.TEXTURE_MIN_FILTER, context.LINEAR_MIPMAP_LINEAR);
        context.samplerParameteri(sampler, context.TEXTURE_MAG_FILTER, context.NEAREST);
        context.bindSampler(0, sampler);
        context.sampleCoverage(0, false);
        context.enable(context.SAMPLE_COVERAGE);
        gl.sampler = sampler;
      }
      return context;
    };
  }
}
