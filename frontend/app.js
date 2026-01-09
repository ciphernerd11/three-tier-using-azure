const BACKEND_URL = "https://anand-backend-dev.azurewebsites.net/api/health";

document.addEventListener("DOMContentLoaded", () => {
  fetch(BACKEND_URL)
    .then(res => res.json())
    .then(data => {
      document.getElementById("status").innerText =
        "Backend Status: " + data.status;
    })
    .catch(() => {
      document.getElementById("status").innerText =
        "Backend not reachable";
    });
});
