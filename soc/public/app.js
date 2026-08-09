document.querySelectorAll("[data-table-search]").forEach((input) => {
    const target = document.querySelector(input.dataset.tableSearch);
    if (!target) return;

    input.addEventListener("input", () => {
        const value = input.value.trim().toLowerCase();
        input.classList.toggle("is-filtered", value !== "");

        target.querySelectorAll("tbody tr").forEach((row) => {
            const matches = value === "" || row.textContent.toLowerCase().includes(value);
            row.hidden = !matches;
            row.classList.toggle("search-hit", value !== "" && matches);
        });
    });
});

const savedSidebarState = localStorage.getItem("sentinelx.sidebar");
if (savedSidebarState === "collapsed") {
    document.body.classList.add("sidebar-collapsed");
}

document.querySelectorAll("[data-sidebar-toggle]").forEach((button) => {
    button.addEventListener("click", () => {
        document.body.classList.toggle("sidebar-collapsed");
        localStorage.setItem(
            "sentinelx.sidebar",
            document.body.classList.contains("sidebar-collapsed") ? "collapsed" : "expanded"
        );
    });
});

document.querySelectorAll(".kpi-value").forEach((item) => {
    const raw = item.textContent.trim();
    if (!/^\d+$/.test(raw)) return;

    const target = Number(raw);
    const duration = 650;
    const start = performance.now();

    const tick = (now) => {
        const progress = Math.min(1, (now - start) / duration);
        const eased = 1 - Math.pow(1 - progress, 3);
        item.textContent = Math.round(target * eased).toString();
        if (progress < 1) requestAnimationFrame(tick);
    };

    item.textContent = "0";
    requestAnimationFrame(tick);
});

document.querySelectorAll("[data-modal-open]").forEach((button) => {
    button.addEventListener("click", () => {
        const modal = document.querySelector(button.dataset.modalOpen);
        if (!modal) return;

        Object.entries(button.dataset).forEach(([key, value]) => {
            if (!key.startsWith("modalValue")) return;
            const field = key.replace("modalValue", "").toLowerCase();
            const input = modal.querySelector(`[data-modal-field="${field}"]`);
            if (input) input.value = value;
            const text = modal.querySelector(`[data-modal-text="${field}"]`);
            if (text) text.textContent = value;
        });

        modal.style.display = "flex";
        showToast("Fenetre ouverte");
    });
});

document.querySelectorAll("[data-modal-close]").forEach((button) => {
    button.addEventListener("click", () => {
        const modal = button.closest(".modal-backdrop");
        if (modal) modal.style.display = "none";
    });
});

document.querySelectorAll(".modal-backdrop").forEach((modal) => {
    modal.addEventListener("click", (event) => {
        if (event.target === modal) modal.style.display = "none";
    });
});

document.querySelectorAll("form").forEach((form) => {
    form.addEventListener("submit", () => {
        const submit = form.querySelector("button[type='submit']");
        if (!submit) return;
        submit.dataset.originalText = submit.textContent;
        submit.textContent = "Traitement...";
    });
});

function updateLiveClock() {
    document.querySelectorAll("[data-live-clock]").forEach((item) => {
        item.textContent = new Date().toLocaleTimeString("fr-FR", {
            hour: "2-digit",
            minute: "2-digit",
            second: "2-digit"
        });
    });
}

function showToast(message) {
    const current = document.querySelector(".toast");
    if (current) current.remove();

    const toast = document.createElement("div");
    toast.className = "toast";
    toast.textContent = message;
    document.body.appendChild(toast);

    setTimeout(() => toast.remove(), 1300);
}

updateLiveClock();
setInterval(updateLiveClock, 1000);
