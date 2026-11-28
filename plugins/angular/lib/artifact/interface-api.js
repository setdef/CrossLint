// SPDX-FileCopyrightText: 2026 Over The Top Marketing
// SPDX-FileCopyrightText: 2026 setdef
// SPDX-License-Identifier: MIT

import { Node } from 'ts-morph';

/** @import { SourceFile } from 'ts-morph' */

// Ported from ng-nudge's lib/artifact/interface-api.js; all reads every interface in a file, where from threw for more or fewer than one, and each includes the properties its interface inherits.
export class InterfaceApi {
  /** @type {Set<string>} */
  properties;

  /** @param {Set<string>} properties */
  constructor(properties) {
    this.properties = properties;
  }

  /** @param {string} name */
  hasInput(name) {
    return this.properties.has(name);
  }

  /** @param {string} name */
  hasOutput(name) {
    return this.properties.has(name);
  }

  /** @param {SourceFile} sourceFile */
  static all(sourceFile) {
    return sourceFile.getInterfaces().map((iface) => {
      const properties = iface.getType().getProperties()
        .filter((symbol) => symbol.getDeclarations().some(Node.isPropertySignature))
        .map((symbol) => symbol.getName());
      return new InterfaceApi(new Set(properties));
    });
  }
}
