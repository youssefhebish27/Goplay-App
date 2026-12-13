// Description: How passwords are hashed (bcrypt). Cost 10 = the usual minimum, about 0.6 s on the free server's
// tenth of a CPU (cost 12 took 2.5 s there: sign up and log in felt stuck). Old cost-12 hashes still check fine.

import bcrypt from "bcryptjs";

export const PASSWORD_COST = 10;

export const hashPassword = (password) => bcrypt.hash(password, PASSWORD_COST);
