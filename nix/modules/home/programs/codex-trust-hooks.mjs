// Trusts the hooks codex.nix writes to $CODEX_HOME/hooks.json, the way the
// Codex TUI does when someone accepts its prompt: `hooks/list` for each hook's
// key and current hash, then a `config/batchWrite` of that hash into
// hooks.state. T3's Codex sessions never show the prompt, and an untrusted hook
// never runs.
//
// Only a hook from that file whose command is one of those given is trusted.
// The commands are store paths, so a hook someone else edits into the file, or
// a changed script, stays untrusted.
//
// usage: node codex-trust-hooks.mjs <codex binary> <hooks.json> <command>...
import { spawn } from 'node:child_process';

const [codex, hooksFile, ...commands] = process.argv.slice(2);
const server = spawn(codex, ['app-server'], { stdio: ['pipe', 'pipe', 'ignore'] });

let nextId = 0;
const pending = new Map();
let buffer = '';
server.stdout.on('data', (chunk) => {
	buffer += chunk;
	let newline;
	while ((newline = buffer.indexOf('\n')) >= 0) {
		const line = buffer.slice(0, newline).trim();
		buffer = buffer.slice(newline + 1);
		if (!line) continue;
		const message = JSON.parse(line);
		const waiter = pending.get(message.id);
		if (!waiter || message.method) continue;
		pending.delete(message.id);
		if (message.error)
			waiter.reject(new Error(`${waiter.method}: ${JSON.stringify(message.error)}`));
		else waiter.resolve(message.result);
	}
});
server.on('exit', (code) => {
	for (const { reject } of pending.values())
		reject(new Error(`codex app-server exited with ${code}`));
});

// A server that neither answers nor exits would otherwise hold the switch.
const deadline = setTimeout(() => {
	console.error('codex hooks: codex app-server did not answer in 60s');
	process.exit(1);
}, 60_000);

const request = (method, params) =>
	new Promise((resolve, reject) => {
		const id = ++nextId;
		pending.set(id, { resolve, reject, method });
		server.stdin.write(JSON.stringify({ id, method, params }) + '\n');
	});

try {
	await request('initialize', { clientInfo: { name: 'dotfiles-codex-hooks', version: '1' } });
	server.stdin.write(JSON.stringify({ method: 'initialized' }) + '\n');

	const ours = async () =>
		(await request('hooks/list', {})).data
			.flatMap((entry) => entry.hooks)
			.filter((hook) => hook.key.startsWith(`${hooksFile}:`) && commands.includes(hook.command));
	const untrusted = (await ours()).filter((hook) => hook.trustStatus !== 'trusted');
	if (untrusted.length) {
		await request('config/batchWrite', {
			edits: [
				{
					keyPath: 'hooks.state',
					value: Object.fromEntries(
						untrusted.map((hook) => [hook.key, { trusted_hash: hook.currentHash }]),
					),
					mergeStrategy: 'upsert',
				},
			],
			reloadUserConfig: true,
		});
	}
	const listed = await ours();
	const missing = commands.filter(
		(command) => !listed.some((hook) => hook.command === command && hook.trustStatus === 'trusted'),
	);
	for (const hook of untrusted) console.log(`codex hooks: trusted ${hook.key}`);
	if (missing.length) throw new Error(`not listed as trusted: ${missing.join(', ')}`);
} catch (err) {
	console.error(`codex hooks: ${err.message}`);
	process.exitCode = 1;
} finally {
	clearTimeout(deadline);
	server.stdin.end();
	server.kill();
}
