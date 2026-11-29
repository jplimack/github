import { add } from "./add.ts";

declare const console: { log(message: string): void };

console.log(String(add(1, 2)));
