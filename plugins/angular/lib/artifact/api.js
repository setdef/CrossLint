// SPDX-FileCopyrightText: 2026 Over The Top Marketing
// SPDX-FileCopyrightText: 2026 setdef
// SPDX-License-Identifier: MIT

import { Node } from 'ts-morph';
import { MissingMember } from './missing-member.js';

/** @import { ClassDeclaration, Decorator, Expression, SourceFile } from 'ts-morph' */
/** @typedef {{ hasInput(name: string): boolean, hasOutput(name: string): boolean }} MemberLookup */

// Ported from ng-nudge's lib/artifact/api.js; it keeps public names rather than types, which ng-nudge collected and never compared; reads decorated properties with no initializer, accessors, model(), outputFromObservable(), and aliases; finds Angular's decorators and functions through the file's imports, as Angular's compiler does; finds a base class through its type, so through mixins; skips static and private members; and takes a source file rather than a path and a project.
export class ComponentApi {
  /** @type {Set<string>} */
  inputs;
  /** @type {Set<string>} */
  outputs;

  /**
   * @param {Set<string>} inputs
   * @param {Set<string>} outputs
   */
  constructor(inputs, outputs) {
    this.inputs = inputs;
    this.outputs = outputs;
  }

  /** @param {string} name */
  hasInput(name) {
    return this.inputs.has(name);
  }

  /** @param {string} name */
  hasOutput(name) {
    return this.outputs.has(name);
  }

  /** @param {MemberLookup} other */
  membersMissingFrom(other) {
    const missingInputs = [...this.inputs]
      .filter((name) => !other.hasInput(name))
      .map((name) => new MissingMember('input', name));
    const missingOutputs = [...this.outputs]
      .filter((name) => !other.hasOutput(name))
      .map((name) => new MissingMember('output', name));
    return missingInputs.concat(missingOutputs);
  }

  /** @param {SourceFile} sourceFile */
  static from(sourceFile) {
    const componentClass = sourceFile.getClasses().find((c) => ComponentApi.#angularDecorator(c, 'Component') !== undefined);
    if (!componentClass) return null;

    /** @type {Set<string>} */
    const inputs = new Set();
    /** @type {Set<string>} */
    const outputs = new Set();
    /** @type {Set<string>} */
    const taken = new Set();

    /** @type {Set<ClassDeclaration>} */
    const seen = new Set();
    /** @type {ClassDeclaration | null} */
    let current = componentClass;
    while (current && !seen.has(current)) {
      seen.add(current);
      ComponentApi.#collectProperties(current, inputs, outputs, taken);
      current = ComponentApi.#baseClass(current);
    }

    return new ComponentApi(inputs, outputs);
  }

  // A subclass's input or output hides a base class's of the same
  // property name.
  /**
   * @param {ClassDeclaration} cls
   * @param {Set<string>} inputs
   * @param {Set<string>} outputs
   * @param {Set<string>} taken
   */
  static #collectProperties(cls, inputs, outputs, taken) {
    if (cls.getSourceFile().isDeclarationFile()) {
      ComponentApi.#collectDeclared(cls, inputs, outputs, taken);
      return;
    }

    for (const member of [...cls.getProperties(), ...cls.getGetAccessors(), ...cls.getSetAccessors()]) {
      const name = ComponentApi.#memberName(member.getNameNode());
      if (name === null || member.isStatic() || taken.has(name)) continue;

      const signal = Node.isPropertyDeclaration(member) ? ComponentApi.#signal(member.getInitializer()) : null;
      const input = ComponentApi.#angularDecorator(member, 'Input');
      const output = ComponentApi.#angularDecorator(member, 'Output');
      /**
       * @param {Set<string>} set
       * @param {string} publicName
       */
      const add = (set, publicName) => {
        set.add(publicName);
        taken.add(name);
      };

      if (signal?.kind === 'input') {
        add(inputs, signal.alias ?? name);
      } else if (signal?.kind === 'model') {
        add(inputs, signal.alias ?? name);
        add(outputs, `${signal.alias ?? name}Change`);
      } else if (signal?.kind === 'output') {
        add(outputs, signal.alias ?? name);
      } else if (input) {
        add(inputs, ComponentApi.#decoratorAlias(input) ?? name);
      } else if (output) {
        add(outputs, ComponentApi.#decoratorAlias(output) ?? name);
      }
    }
  }

  // A class from a declaration file, such as a package's, has no
  // decorators or initializers. Angular's compiler wrote its inputs and
  // outputs into the type of its definition, by property name, as
  // `static ɵdir: ɵɵDirectiveDeclaration<Base, never, never, { "label":
  // { "alias": "caption"; ... } }, { "closed": "closed" }, ...>`, and
  // reads them from there.
  /**
   * @param {ClassDeclaration} cls
   * @param {Set<string>} inputs
   * @param {Set<string>} outputs
   * @param {Set<string>} taken
   */
  static #collectDeclared(cls, inputs, outputs, taken) {
    const definition = cls.getStaticProperty('ɵcmp') ?? cls.getStaticProperty('ɵdir');
    const type = Node.isPropertyDeclaration(definition) ? definition.getTypeNode() : undefined;
    const [, , , declaredInputs, declaredOutputs] = Node.isTypeReference(type) ? type.getTypeArguments() : [];
    const found = [
      ...ComponentApi.#declaredBindings(declaredInputs).map(([name, alias]) => ({ set: inputs, name, alias })),
      ...ComponentApi.#declaredBindings(declaredOutputs).map(([name, alias]) => ({ set: outputs, name, alias })),
    ].filter(({ name }) => !taken.has(name));

    for (const { set, alias } of found) set.add(alias);
    for (const { name } of found) taken.add(name);
  }

  // Each property name and public name in a definition's map of inputs
  // or of outputs: { "label": { "alias": "caption"; ... } } for an input,
  // and { "label": "caption" } for an output or an older Angular's input.
  /**
   * @param {Node | undefined} map
   * @returns {[string, string][]}
   */
  static #declaredBindings(map) {
    if (!Node.isTypeLiteral(map)) return [];
    return map.getProperties().flatMap((property) => {
      const value = property.getTypeNode();
      const aliasType = Node.isTypeLiteral(value)
        ? value.getProperties().find((each) => ComponentApi.#memberName(each.getNameNode()) === 'alias')?.getTypeNode()
        : value;
      const alias = Node.isLiteralTypeNode(aliasType) ? aliasType.getLiteral() : undefined;
      const name = ComponentApi.#memberName(property.getNameNode());
      return name !== null && Node.isStringLiteral(alias) ? [[name, alias.getLiteralValue()]] : [];
    });
  }

  // A member's name as Angular's compiler takes it, from an identifier or
  // a quoted name; null for any other, such as a computed name, which it
  // skips.
  /** @param {Node} nameNode */
  static #memberName(nameNode) {
    if (Node.isIdentifier(nameNode)) return nameNode.getText();
    if (Node.isStringLiteral(nameNode)) return nameNode.getLiteralValue();
    return null;
  }

  // What a property's initializer makes it, and the alias it gives, as
  // Angular's compiler reads them: a call of input(), input.required(),
  // model(), model.required(), output(), or outputFromObservable(), in
  // parentheses or with as or neither, each imported from Angular under
  // any name or through a namespace.
  /** @param {Expression | undefined} initializer */
  static #signal(initializer) {
    let call = initializer;
    while (Node.isParenthesizedExpression(call) || Node.isAsExpression(call)) call = call.getExpression();
    if (!Node.isCallExpression(call)) return null;

    const callee = call.getExpression();
    const required = Node.isPropertyAccessExpression(callee) && callee.getName() === 'required';
    const api = ComponentApi.#imported(required ? callee.getExpression() : callee);
    const [first, second] = call.getArguments();
    if (api?.module === '@angular/core' && (api.name === 'input' || api.name === 'model')) {
      return { kind: api.name, alias: ComponentApi.#alias(required ? first : second) };
    }
    if (required) return null;
    if (api?.module === '@angular/core' && api.name === 'output') return { kind: 'output', alias: ComponentApi.#alias(first) };
    if (api?.module === '@angular/core/rxjs-interop' && api.name === 'outputFromObservable') return { kind: 'output', alias: ComponentApi.#alias(second) };
    return null;
  }

  // The alias an options object gives, as in input(0, { alias: 'x' }).
  // Angular's compiler takes it only as a string written there.
  /** @param {Node | undefined} options */
  static #alias(options) {
    if (!options || !Node.isObjectLiteralExpression(options)) return null;
    const property = options.getProperty('alias');
    const value = property && Node.isPropertyAssignment(property) ? property.getInitializer() : undefined;
    return Node.isStringLiteral(value) || Node.isNoSubstitutionTemplateLiteral(value) ? value.getLiteralValue() : null;
  }

  // The alias @Input or @Output gives, as a string or in its options.
  // Angular's compiler evaluates it, so it may be a constant's.
  /** @param {Decorator} decorator */
  static #decoratorAlias(decorator) {
    const [first] = decorator.getArguments();
    const property = Node.isObjectLiteralExpression(first) ? first.getProperty('alias') : undefined;
    const alias = Node.isPropertyAssignment(property) ? property.getInitializer() : first;
    const type = alias?.getType();
    return type?.isStringLiteral() ? String(type.getLiteralValue()) : null;
  }

  // The decorator named for Angular's of this name, as Angular's
  // compiler finds it: through an import from @angular/core, under any
  // name or through a namespace.
  /**
   * @param {{ getDecorators(): Decorator[] }} decorated
   * @param {string} name
   */
  static #angularDecorator(decorated, name) {
    return decorated.getDecorators().find((decorator) => {
      const expression = decorator.getExpression();
      const api = ComponentApi.#imported(Node.isCallExpression(expression) ? expression.getExpression() : expression);
      return api?.module === '@angular/core' && api.name === name;
    });
  }

  // The module and the name a reference is imported by, from the file's
  // import declarations, as in `input`, `sigInput` from
  // `import { input as sigInput }`, or `ng.input`; null for a name the
  // file declares itself.
  /**
   * @param {Node} reference
   * @returns {{ module: string | undefined, name: string } | null}
   */
  static #imported(reference) {
    const namespace = Node.isPropertyAccessExpression(reference) ? reference.getExpression() : null;
    const name = Node.isPropertyAccessExpression(reference) ? reference.getName() : reference.getText();
    const declarations = (namespace ?? reference).getSymbol()?.getDeclarations() ?? [];
    const declaration = declarations.length === 1 ? declarations[0] : undefined;

    if (namespace) {
      if (!Node.isNamespaceImport(declaration)) return null;
      return { module: declaration.getFirstAncestor(Node.isImportDeclaration)?.getModuleSpecifierValue(), name };
    }
    if (!Node.isImportSpecifier(declaration)) return null;
    return { module: declaration.getImportDeclaration().getModuleSpecifierValue(), name: declaration.getName() };
  }

  // The class a class extends, found through its type, so through
  // imports, path aliases, re-exports, packages, and mixins.
  /** @param {ClassDeclaration} cls */
  static #baseClass(cls) {
    const types = cls.getType().getBaseTypes().flatMap((each) => (each.isIntersection() ? each.getIntersectionTypes() : [each]));
    for (const type of types) {
      const declaration = type.getSymbol()?.getDeclarations().find(Node.isClassDeclaration);
      if (declaration) return declaration;
    }
    return null;
  }
}
