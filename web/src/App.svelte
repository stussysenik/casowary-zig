<script>
    import { onMount } from "svelte";
    import { initSolver } from "./solver.js";

    let solver;
    let containerWidth = 0;
    let containerHeight = 0;

    // Layout state
    let w1 = 300;
    let w2 = 400;
    let w3 = 300;

    // Variables (for real solver)
    let varW1, varW2, varW3, varTotal;

    let mounted = false;
    let solverLoaded = false;

    onMount(async () => {
        mounted = true;
        updateDimensions();
        window.addEventListener("resize", updateDimensions);

        try {
            // Attempt to load real solver
            // solver = await initSolver('/solver.wasm');
            // setupConstraints();
            // solverLoaded = true;
            
            // For now, use the robust mock to ensure the demo works
            setupMockSolver();
        } catch (e) {
            console.error("WASM Solver failed to load, using mock", e);
            setupMockSolver();
        }
    });

    function updateDimensions() {
        containerWidth = window.innerWidth;
        containerHeight = window.innerHeight;
        if (solver) {
            if (solverLoaded) {
                solver.suggestValue(varTotal, containerWidth);
                syncLayout();
            } else {
                // Mock resize logic
                const ratio = containerWidth / (w1 + w2 + w3);
                w1 *= ratio;
                w2 *= ratio;
                w3 *= ratio;
            }
        }
    }

    function setupMockSolver() {
        solver = {
            suggestValue: (id, val) => {
                if (id === "sep1") {
                    const newW1 = Math.max(150, Math.min(val, containerWidth - 350));
                    const remaining = containerWidth - newW1;
                    const oldW2W3 = w2 + w3;
                    w1 = newW1;
                    w2 = (w2 / oldW2W3) * remaining;
                    w3 = (w3 / oldW2W3) * remaining;
                } else if (id === "sep2") {
                    const newW1W2 = Math.max(350, Math.min(val, containerWidth - 150));
                    const newW3 = containerWidth - newW1W2;
                    const oldW1W2 = w1 + w2;
                    w3 = newW3;
                    w1 = (w1 / oldW1W2) * newW1W2;
                    w2 = (w2 / oldW1W2) * newW1W2;
                }
            },
            getValue: (id) => {
                if (id === "w1") return w1;
                if (id === "w2") return w2;
                if (id === "w3") return w3;
            }
        };
    }

    function setupConstraints() {
        // Real constraint setup would go here
        // varW1 = solver.createVariable();
        // varW2 = solver.createVariable();
        // varW3 = solver.createVariable();
        // varTotal = solver.createVariable();
        // ... add constraints ...
    }

    function syncLayout() {
        w1 = solver.getValue(varW1);
        w2 = solver.getValue(varW2);
        w3 = solver.getValue(varW3);
    }

    function handleDrag(id, e) {
        if (!solver) return;
        solver.suggestValue(id, e.clientX);
    }

    let activeSeparator = null;

    function onMouseDown(id) {
        activeSeparator = id;
        window.addEventListener("mousemove", onMouseMove);
        window.addEventListener("mouseup", onMouseUp);
    }

    function onMouseMove(e) {
        if (activeSeparator) {
            handleDrag(activeSeparator, e);
        }
    }

    function onMouseUp() {
        activeSeparator = null;
        window.removeEventListener("mousemove", onMouseMove);
        window.removeEventListener("mouseup", onMouseUp);
    }
</script>

{#if mounted}
<main style="width: {containerWidth}px; height: {containerHeight}px;">
    <header>
        <div class="logo">CASOWARY / ZIG</div>
        <nav>
            <a href="#about">ABOUT</a>
            <a href="#work">WORK</a>
            <a href="#contact">CONTACT</a>
        </nav>
    </header>

    <div class="layout-container">
        <!-- Section 1: Bio -->
        <section class="panel" style="width: {w1}px;">
            <div class="content">
                <h2>01 / BIO</h2>
                <p>Digital architect crafting high-performance systems with Zig and Rust. Specialized in constraint-based layouts and low-level optimization.</p>
                <div class="tag">SYSTEMS</div>
                <div class="tag">WASM</div>
                <div class="tag">GRAPHICS</div>
            </div>
        </section>

        <div class="separator" on:mousedown={() => onMouseDown("sep1")}>
            <div class="line"></div>
        </div>

        <!-- Section 2: Work -->
        <section class="panel gray" style="width: {w2}px;">
            <div class="content">
                <h2>02 / WORK</h2>
                <ul class="project-list">
                    <li>
                        <span class="year">2026</span>
                        <span class="title">CASOWARY-ZIG</span>
                    </li>
                    <li>
                        <span class="year">2025</span>
                        <span class="title">PIXEL-ENGINE</span>
                    </li>
                    <li>
                        <span class="year">2024</span>
                        <span class="title">VOID-RT</span>
                    </li>
                </ul>
            </div>
        </section>

        <div class="separator" on:mousedown={() => onMouseDown("sep2")}>
            <div class="line"></div>
        </div>

        <!-- Section 3: Contact -->
        <section class="panel" style="width: {w3}px;">
            <div class="content">
                <h2>03 / CONTACT</h2>
                <div class="contact-links">
                    <a href="mailto:hello@example.com">EMAIL</a>
                    <a href="https://github.com">GITHUB</a>
                    <a href="https://twitter.com">TWITTER</a>
                </div>
                <div class="footer-note">
                    SOLVER STATUS: {solverLoaded ? 'ACTIVE (WASM)' : 'SIMULATED'}
                </div>
            </div>
        </section>
    </div>
</main>
{/if}

<style>
    :global(body) {
        background-color: #fff;
        color: #000;
        margin: 0;
        padding: 0;
        overflow: hidden;
        cursor: default;
    }

    main {
        display: flex;
        flex-direction: column;
    }

    header {
        height: 80px;
        display: flex;
        justify-content: space-between;
        align-items: center;
        padding: 0 40px;
        border-bottom: 1px solid #eee;
        flex-shrink: 0;
    }

    .logo {
        font-weight: 900;
        font-size: 1.2rem;
        letter-spacing: 0.2rem;
    }

    nav a {
        color: #666;
        text-decoration: none;
        margin-left: 30px;
        font-size: 0.8rem;
        letter-spacing: 0.1rem;
        transition: color 0.2s;
    }

    nav a:hover {
        color: #000;
    }

    .layout-container {
        display: flex;
        flex-grow: 1;
        overflow: hidden;
    }

    .panel {
        height: 100%;
        overflow-y: auto;
        position: relative;
        transition: background-color 0.3s;
    }

    .panel.gray {
        background-color: #f9f9f9;
    }

    .content {
        padding: 60px 40px;
    }

    h2 {
        font-size: 0.8rem;
        color: #aaa;
        margin-bottom: 40px;
        letter-spacing: 0.1rem;
    }

    p {
        font-size: 1.5rem;
        line-height: 1.4;
        font-weight: 300;
        margin-bottom: 40px;
    }

    .tag {
        display: inline-block;
        border: 1px solid #eee;
        padding: 4px 12px;
        font-size: 0.7rem;
        margin-right: 10px;
        color: #888;
    }

    .separator {
        width: 1px;
        background-color: #eee;
        position: relative;
        cursor: col-resize;
        z-index: 10;
        transition: background-color 0.2s;
    }

    .separator:hover {
        background-color: #000;
    }

    .separator .line {
        position: absolute;
        top: 0;
        bottom: 0;
        left: -5px;
        right: -5px;
    }

    .project-list {
        list-style: none;
        padding: 0;
    }

    .project-list li {
        padding: 20px 0;
        border-bottom: 1px solid #f0f0f0;
        display: flex;
        justify-content: space-between;
        align-items: center;
    }

    .year {
        color: #ccc;
        font-size: 0.8rem;
    }

    .title {
        font-size: 1.2rem;
        font-weight: 500;
    }

    .contact-links {
        display: flex;
        flex-direction: column;
    }

    .contact-links a {
        font-size: 2rem;
        color: #000;
        text-decoration: none;
        margin-bottom: 20px;
        font-weight: 200;
        transition: transform 0.2s;
    }

    .contact-links a:hover {
        transform: translateX(10px);
        color: #aaa;
    }

    .footer-note {
        position: absolute;
        bottom: 40px;
        left: 40px;
        font-size: 0.6rem;
        color: #ddd;
        letter-spacing: 0.1rem;
    }

    /* Custom Scrollbar */
    .panel::-webkit-scrollbar {
        width: 4px;
    }
    .panel::-webkit-scrollbar-track {
        background: #fff;
    }
    .panel::-webkit-scrollbar-thumb {
        background: #eee;
    }
    .panel::-webkit-scrollbar-thumb:hover {
        background: #ddd;
    }
</style>
