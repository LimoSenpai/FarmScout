const ANSWERS = {
	unknown: "There is no collection with this number. It may be deleted already.",
	often: "That was a lot of tries in a short time. Please try again in an hour.",
};
const answer = document.getElementById("answer");

document.getElementById("delete").addEventListener("submit", async (event) => {
	event.preventDefault();
	const button = event.target.querySelector("button");
	button.disabled = true;
	answer.textContent = "";
	try {
		const response = await fetch("/api/delete", {
			method: "POST",
			headers: { "Content-Type": "application/json" },
			body: JSON.stringify({ number: document.getElementById("number").value }),
		});
		const result = await response.json();
		answer.textContent = result.deleted ? "Your collection is deleted." : ANSWERS[result.error] || "That didn't work. Please try again in a few minutes.";
	} catch {
		answer.textContent = "That didn't work. Please try again in a few minutes.";
	}
	button.disabled = false;
});
