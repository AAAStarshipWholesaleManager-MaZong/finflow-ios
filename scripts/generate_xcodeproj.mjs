#!/usr/bin/env node
/**
 * Generates FinFlow.xcodeproj from the source tree.
 *
 * The project is checked in, so XcodeGen is not required to open FinFlow. Re-run this
 * script after adding or removing source files:
 *   node scripts/generate_xcodeproj.mjs
 */
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const projectRoot = path.resolve(__dirname, '..');
const appRoot = path.join(projectRoot, 'FinFlow');
const testsRoot = path.join(projectRoot, 'FinFlowTests');
const uiTestsRoot = path.join(projectRoot, 'FinFlowUITests');
const widgetRoot = path.join(projectRoot, 'FinFlowWidgets');
const outputDir = path.join(projectRoot, 'FinFlow.xcodeproj');
const schemeDir = path.join(outputDir, 'xcshareddata', 'xcschemes');

const idCache = new Map();
function makeID(key) {
  if (!idCache.has(key)) {
    idCache.set(key, crypto.createHash('sha1').update(key).digest('hex').slice(0, 24).toUpperCase());
  }
  return idCache.get(key);
}

const fileRefs = [];
const buildFiles = [];
const appSourceBuildFiles = [];
const appResourceBuildFiles = [];
const testSourceBuildFiles = [];
const uiTestSourceBuildFiles = [];
const widgetSourceBuildFiles = [];
const groups = [];
const sourceFilesSeen = new Set();

const sourcesRootID = makeID('phase:sources:app');
const frameworksAppID = makeID('phase:frameworks:app');
const resourcesAppID = makeID('phase:resources:app');
const sourcesTestsID = makeID('phase:sources:tests');
const frameworksTestsID = makeID('phase:frameworks:tests');
const resourcesTestsID = makeID('phase:resources:tests');
const sourcesUITestsID = makeID('phase:sources:uitests');
const frameworksUITestsID = makeID('phase:frameworks:uitests');
const resourcesUITestsID = makeID('phase:resources:uitests');
const sourcesWidgetID = makeID('phase:sources:widgets');
const frameworksWidgetID = makeID('phase:frameworks:widgets');
const resourcesWidgetID = makeID('phase:resources:widgets');
const embedWidgetPhaseID = makeID('phase:embed:widgets');

function relativeToProjectRoot(absPath) {
  return path.relative(projectRoot, absPath).split(path.sep).join('/');
}

function addFileRef(key, { name, path: filePath, fileType, sourceTree = '<group>' }) {
  const id = makeID(`fileref:${key}`);
  fileRefs.push({ id, name, path: filePath, fileType, sourceTree });
  return id;
}

function addBuildFile(fileRefID, key, label) {
  const id = makeID(`buildfile:${key}`);
  buildFiles.push({ id, fileRefID, label });
  return id;
}

function collectDirectory(absDir, groupKeyPrefix, kind) {
  const rel = relativeToProjectRoot(absDir);
  const groupName = path.basename(absDir);
  const groupID = makeID(`group:${rel}`);

  const entries = fs.readdirSync(absDir, { withFileTypes: true })
    .filter((entry) => entry.name !== '.DS_Store')
    .sort((a, b) => {
      if (a.isDirectory() !== b.isDirectory()) return a.isDirectory() ? -1 : 1;
      return a.name.localeCompare(b.name);
    });

  const children = [];

  for (const entry of entries) {
    const absEntry = path.join(absDir, entry.name);
    const relEntry = relativeToProjectRoot(absEntry);

    if (entry.isDirectory()) {
      if (entry.name === 'Assets.xcassets' && kind === 'app') {
        const refID = addFileRef(relEntry, {
          name: entry.name,
          path: entry.name,
          fileType: 'folder.assetcatalog'
        });
        children.push(refID);
        appResourceBuildFiles.push(
          addBuildFile(refID, relEntry, `${entry.name} in Resources`)
        );
      } else {
        const child = collectDirectory(absEntry, `${groupKeyPrefix}/${entry.name}`, kind);
        children.push(child.groupID);
      }
      continue;
    }

    if (!entry.name.endsWith('.swift')) continue;

    const refID = addFileRef(relEntry, {
      name: entry.name,
      path: entry.name,
      fileType: 'sourcecode.swift'
    });
    children.push(refID);

    if (kind === 'app') {
      appSourceBuildFiles.push(
        addBuildFile(refID, relEntry, `${entry.name} in Sources`)
      );
    } else if (kind === 'uiTest') {
      uiTestSourceBuildFiles.push(
        addBuildFile(refID, relEntry, `${entry.name} in Sources`)
      );
    } else if (kind === 'widget') {
      widgetSourceBuildFiles.push(
        addBuildFile(refID, relEntry, `${entry.name} in Sources`)
      );
    } else {
      testSourceBuildFiles.push(
        addBuildFile(refID, relEntry, `${entry.name} in Sources`)
      );
    }
    sourceFilesSeen.add(relEntry);
  }

  groups.push({
    id: groupID,
    name: groupName,
    path: groupName,
    children,
    sourceTree: '<group>',
    isRootGroup: false
  });

  return { groupID, children };
}

const appFiles = collectDirectory(appRoot, 'app', 'app');
const testFiles = collectDirectory(testsRoot, 'tests', 'test');
const uiTestFiles = collectDirectory(uiTestsRoot, 'uitests', 'uiTest');
const widgetFiles = collectDirectory(widgetRoot, 'widgets', 'widget');

// The summary model is shared verbatim between the app and the widget
// extension. Reuse the app file reference in the widget Sources phase.
const widgetSharedRefID = makeID('fileref:FinFlow/Shared/FinFlowWidgetSnapshot.swift');
if (!fileRefs.some((ref) => ref.id === widgetSharedRefID)) {
  throw new Error('Shared WidgetKit snapshot source was not collected from FinFlow/Shared');
}
widgetSourceBuildFiles.push(
  addBuildFile(widgetSharedRefID, 'widget-shared:FinFlowWidgetSnapshot.swift', 'FinFlowWidgetSnapshot.swift in Sources')
);

// Top-level source groups. collectDirectory names them after their folder, which is
// already the correct path relative to the project root.
const appGroup = groups.find((group) => group.id === appFiles.groupID);
const testGroup = groups.find((group) => group.id === testFiles.groupID);
const uiTestGroup = groups.find((group) => group.id === uiTestFiles.groupID);
const widgetGroup = groups.find((group) => group.id === widgetFiles.groupID);
if (appGroup) appGroup.path = 'FinFlow';
if (testGroup) testGroup.path = 'FinFlowTests';
if (uiTestGroup) uiTestGroup.path = 'FinFlowUITests';
if (widgetGroup) widgetGroup.path = 'FinFlowWidgets';

const appTargetID = makeID('target:app');
const testTargetID = makeID('target:tests');
const uiTestTargetID = makeID('target:uitests');
const widgetTargetID = makeID('target:widgets');
const appProductID = makeID('product:app');
const testProductID = makeID('product:tests');
const uiTestProductID = makeID('product:uitests');
const widgetProductID = makeID('product:widgets');
const productGroupID = makeID('group:products');
const mainGroupID = makeID('group:main');
const projectID = makeID('project');

fileRefs.push({
  id: appProductID,
  name: 'FinFlow.app',
  path: 'FinFlow.app',
  fileType: 'wrapper.application',
  sourceTree: 'BUILT_PRODUCTS_DIR',
  explicit: true
});
fileRefs.push({
  id: testProductID,
  name: 'FinFlowTests.xctest',
  path: 'FinFlowTests.xctest',
  fileType: 'wrapper.cfbundle',
  sourceTree: 'BUILT_PRODUCTS_DIR',
  explicit: true
});
fileRefs.push({
  id: uiTestProductID,
  name: 'FinFlowUITests.xctest',
  path: 'FinFlowUITests.xctest',
  fileType: 'wrapper.cfbundle',
  sourceTree: 'BUILT_PRODUCTS_DIR',
  explicit: true
});
fileRefs.push({
  id: widgetProductID,
  name: 'FinFlowWidgets.appex',
  path: 'FinFlowWidgets.appex',
  fileType: 'wrapper.app-extension',
  sourceTree: 'BUILT_PRODUCTS_DIR',
  explicit: true
});
const widgetEmbedBuildFileID = addBuildFile(
  widgetProductID,
  'embed:widgets',
  'FinFlowWidgets.appex in Embed Foundation Extensions'
);

groups.push({
  id: productGroupID,
  name: 'Products',
  path: null,
  children: [appProductID, testProductID, uiTestProductID, widgetProductID],
  sourceTree: '<group>',
  isRootGroup: false
});
groups.push({
  id: mainGroupID,
  name: null,
  path: null,
  children: [appFiles.groupID, testFiles.groupID, uiTestFiles.groupID, widgetFiles.groupID, productGroupID],
  sourceTree: '<group>',
  isRootGroup: true
});

// Validate that every Swift file in the source folders is part of the project.
function walkSwift(dir, result = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const abs = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (entry.name !== 'Assets.xcassets') walkSwift(abs, result);
    } else if (entry.name.endsWith('.swift')) {
      result.push(relativeToProjectRoot(abs));
    }
  }
  return result;
}
for (const rel of [...walkSwift(appRoot), ...walkSwift(testsRoot), ...walkSwift(uiTestsRoot), ...walkSwift(widgetRoot)]) {
  if (!sourceFilesSeen.has(rel)) {
    throw new Error(`Source file was not collected: ${rel}`);
  }
}

function q(value) {
  if (/^[A-Za-z0-9_./$\-]+$/.test(value)) return value;
  return `"${String(value).replaceAll('\\', '\\\\').replaceAll('"', '\\"')}"`;
}

function settingsBlock(lines, indent = '\t\t\t\t') {
  return lines.map((line) => `${indent}${line}`).join('\n');
}

const commonProjectSettings = {
  Debug: [
    'ALWAYS_SEARCH_USER_PATHS = NO;',
    'ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = YES;',
    'CLANG_ANALYZER_NONNULL = YES;',
    'CLANG_ENABLE_MODULES = YES;',
    'CLANG_ENABLE_OBJC_ARC = YES;',
    'CLANG_CXX_LANGUAGE_STANDARD = "gnu++20";',
    'COPY_PHASE_STRIP = NO;',
    'DEBUG_INFORMATION_FORMAT = dwarf;',
    'ENABLE_STRICT_OBJC_MSGSEND = YES;',
    'ENABLE_TESTABILITY = YES;',
    'GCC_C_LANGUAGE_STANDARD = gnu17;',
    'GCC_DYNAMIC_NO_PIC = NO;',
    'GCC_NO_COMMON_BLOCKS = YES;',
    'GCC_OPTIMIZATION_LEVEL = 0;',
    'GCC_PREPROCESSOR_DEFINITIONS = (',
    '\t"DEBUG=1",',
    '\t"$(inherited)",',
    ');',
    'IPHONEOS_DEPLOYMENT_TARGET = 17.0;',
    'MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;',
    'ONLY_ACTIVE_ARCH = YES;',
    'SDKROOT = iphoneos;',
    'SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(inherited)";',
    'SWIFT_OPTIMIZATION_LEVEL = "-Onone";',
    'SWIFT_VERSION = 5.0;'
  ],
  Release: [
    'ALWAYS_SEARCH_USER_PATHS = NO;',
    'ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = YES;',
    'CLANG_ANALYZER_NONNULL = YES;',
    'CLANG_ENABLE_MODULES = YES;',
    'CLANG_ENABLE_OBJC_ARC = YES;',
    'CLANG_CXX_LANGUAGE_STANDARD = "gnu++20";',
    'COPY_PHASE_STRIP = NO;',
    'DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";',
    'ENABLE_NS_ASSERTIONS = NO;',
    'ENABLE_STRICT_OBJC_MSGSEND = YES;',
    'GCC_C_LANGUAGE_STANDARD = gnu17;',
    'GCC_NO_COMMON_BLOCKS = YES;',
    'IPHONEOS_DEPLOYMENT_TARGET = 17.0;',
    'MTL_ENABLE_DEBUG_INFO = NO;',
    'SDKROOT = iphoneos;',
    'SWIFT_COMPILATION_MODE = wholemodule;',
    'SWIFT_OPTIMIZATION_LEVEL = "-O";',
    'SWIFT_VERSION = 5.0;',
    'VALIDATE_PRODUCT = YES;'
  ]
};

const appTargetSettings = [
  'ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;',
  'ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;',
  'CODE_SIGN_STYLE = Automatic;',
  'CODE_SIGN_ENTITLEMENTS = FinFlow/Resources/FinFlow.entitlements;',
  'CURRENT_PROJECT_VERSION = 1;',
  'DEVELOPMENT_TEAM = "";',
  'ENABLE_PREVIEWS = YES;',
  'GENERATE_INFOPLIST_FILE = YES;',
  'INFOPLIST_FILE = FinFlow/Resources/Info.plist;',
  'INFOPLIST_KEY_CFBundleDisplayName = FinFlow;',
  'INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.finance";',
  'INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;',
  'INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents = YES;',
  'INFOPLIST_KEY_UILaunchScreen_Generation = YES;',
  'INFOPLIST_KEY_UISupportedInterfaceOrientations = UIInterfaceOrientationPortrait;',
  'IPHONEOS_DEPLOYMENT_TARGET = 17.0;',
  'LD_RUNPATH_SEARCH_PATHS = (',
  '\t"$(inherited)",',
  '\t"@executable_path/Frameworks",',
  ');',
  'MARKETING_VERSION = 1.0;',
  'PRODUCT_BUNDLE_IDENTIFIER = com.finflow.app;',
  'PRODUCT_NAME = "$(TARGET_NAME)";',
  'SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";',
  'SWIFT_EMIT_LOC_STRINGS = YES;',
  'SWIFT_STRICT_CONCURRENCY = minimal;',
  'SWIFT_VERSION = 5.0;',
  'TARGETED_DEVICE_FAMILY = 1;'
];

const testTargetSettings = [
  'BUNDLE_LOADER = "$(TEST_HOST)";',
  'CODE_SIGN_STYLE = Automatic;',
  'CURRENT_PROJECT_VERSION = 1;',
  'DEVELOPMENT_TEAM = "";',
  'GENERATE_INFOPLIST_FILE = YES;',
  'IPHONEOS_DEPLOYMENT_TARGET = 17.0;',
  'MARKETING_VERSION = 1.0;',
  'PRODUCT_BUNDLE_IDENTIFIER = com.finflow.app.tests;',
  'PRODUCT_NAME = "$(TARGET_NAME)";',
  'SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";',
  'SWIFT_EMIT_LOC_STRINGS = NO;',
  'SWIFT_STRICT_CONCURRENCY = minimal;',
  'SWIFT_VERSION = 5.0;',
  'TARGETED_DEVICE_FAMILY = 1;',
  'TEST_HOST = "$(BUILT_PRODUCTS_DIR)/FinFlow.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/FinFlow";'
];

const uiTestTargetSettings = [
  'CODE_SIGN_STYLE = Automatic;',
  'CURRENT_PROJECT_VERSION = 1;',
  'DEVELOPMENT_TEAM = "";',
  'GENERATE_INFOPLIST_FILE = YES;',
  'IPHONEOS_DEPLOYMENT_TARGET = 17.0;',
  'MARKETING_VERSION = 1.0;',
  'PRODUCT_BUNDLE_IDENTIFIER = com.finflow.app.uitests;',
  'PRODUCT_NAME = "$(TARGET_NAME)";',
  'SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";',
  'SWIFT_EMIT_LOC_STRINGS = NO;',
  'SWIFT_STRICT_CONCURRENCY = minimal;',
  'SWIFT_VERSION = 5.0;',
  'TARGETED_DEVICE_FAMILY = 1;',
  'TEST_TARGET_NAME = FinFlow;'
];

const widgetTargetSettings = [
  'APPLICATION_EXTENSION_API_ONLY = YES;',
  'CODE_SIGN_ENTITLEMENTS = FinFlowWidgets/FinFlowWidgets.entitlements;',
  'CODE_SIGN_STYLE = Automatic;',
  'CURRENT_PROJECT_VERSION = 1;',
  'DEVELOPMENT_TEAM = "";',
  'GENERATE_INFOPLIST_FILE = YES;',
  'INFOPLIST_FILE = FinFlowWidgets/Info.plist;',
  'IPHONEOS_DEPLOYMENT_TARGET = 17.0;',
  'LD_RUNPATH_SEARCH_PATHS = (',
  '\t"$(inherited)",',
  '\t"@executable_path/Frameworks",',
  '\t"@executable_path/../../Frameworks",',
  ');',
  'MARKETING_VERSION = 1.0;',
  'PRODUCT_BUNDLE_IDENTIFIER = com.finflow.app.widgets;',
  'PRODUCT_NAME = "$(TARGET_NAME)";',
  'SKIP_INSTALL = YES;',
  'SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";',
  'SWIFT_EMIT_LOC_STRINGS = YES;',
  'SWIFT_STRICT_CONCURRENCY = minimal;',
  'SWIFT_VERSION = 5.0;',
  'TARGETED_DEVICE_FAMILY = 1;'
];

const projectDebugConfigID = makeID('config:project:Debug');
const projectReleaseConfigID = makeID('config:project:Release');
const projectConfigListID = makeID('configlist:project');
const appDebugConfigID = makeID('config:app:Debug');
const appReleaseConfigID = makeID('config:app:Release');
const appConfigListID = makeID('configlist:app');
const testDebugConfigID = makeID('config:tests:Debug');
const testReleaseConfigID = makeID('config:tests:Release');
const testConfigListID = makeID('configlist:tests');
const targetDependencyID = makeID('dependency:tests');
const targetProxyID = makeID('proxy:tests');
const uiTestDebugConfigID = makeID('config:uitests:Debug');
const uiTestReleaseConfigID = makeID('config:uitests:Release');
const uiTestConfigListID = makeID('configlist:uitests');
const uiTestTargetDependencyID = makeID('dependency:uitests');
const uiTestTargetProxyID = makeID('proxy:uitests');
const widgetDebugConfigID = makeID('config:widgets:Debug');
const widgetReleaseConfigID = makeID('config:widgets:Release');
const widgetConfigListID = makeID('configlist:widgets');
const widgetTargetDependencyID = makeID('dependency:widgets');
const widgetTargetProxyID = makeID('proxy:widgets');

const lines = [];
lines.push('// !$*UTF8*$!');
lines.push('{');
lines.push('\tarchiveVersion = 1;');
lines.push('\tclasses = {');
lines.push('\t};');
lines.push('\tobjectVersion = 56;');
lines.push('\tobjects = {');
lines.push('');

// PBXBuildFile
lines.push('/* Begin PBXBuildFile section */');
for (const buildFile of buildFiles) {
  lines.push(`\t\t${buildFile.id} /* ${buildFile.label} */ = {isa = PBXBuildFile; fileRef = ${buildFile.fileRefID}; };`);
}
lines.push('/* End PBXBuildFile section */');
lines.push('');

// PBXContainerItemProxy
lines.push('/* Begin PBXContainerItemProxy section */');
lines.push(`\t\t${targetProxyID} /* PBXContainerItemProxy */ = {`);
lines.push('\t\t\tisa = PBXContainerItemProxy;');
lines.push(`\t\t\tcontainerPortal = ${projectID} /* Project object */;`);
lines.push('\t\t\tproxyType = 1;');
lines.push(`\t\t\tremoteGlobalIDString = ${appTargetID};`);
lines.push('\t\t\tremoteInfo = FinFlow;');
lines.push('\t\t};');
lines.push(`\t\t${uiTestTargetProxyID} /* PBXContainerItemProxy */ = {`);
lines.push('\t\t\tisa = PBXContainerItemProxy;');
lines.push(`\t\t\tcontainerPortal = ${projectID} /* Project object */;`);
lines.push('\t\t\tproxyType = 1;');
lines.push(`\t\t\tremoteGlobalIDString = ${appTargetID};`);
lines.push('\t\t\tremoteInfo = FinFlow;');
lines.push('\t\t};');
lines.push(`\t\t${widgetTargetProxyID} /* PBXContainerItemProxy */ = {`);
lines.push('\t\t\tisa = PBXContainerItemProxy;');
lines.push(`\t\t\tcontainerPortal = ${projectID} /* Project object */;`);
lines.push('\t\t\tproxyType = 1;');
lines.push(`\t\t\tremoteGlobalIDString = ${widgetTargetID};`);
lines.push('\t\t\tremoteInfo = FinFlowWidgets;');
lines.push('\t\t};');
lines.push('/* End PBXContainerItemProxy section */');
lines.push('');

// PBXFileReference
lines.push('/* Begin PBXFileReference section */');
for (const ref of fileRefs) {
  lines.push(`\t\t${ref.id} /* ${ref.name} */ = {isa = PBXFileReference;`);
  if (ref.explicit) lines.push('\t\t\texplicitFileType = ' + ref.fileType + ';');
  else lines.push('\t\t\tlastKnownFileType = ' + ref.fileType + ';');
  lines.push('\t\t\tpath = ' + q(ref.path) + ';');
  lines.push('\t\t\tsourceTree = ' + q(ref.sourceTree) + ';');
  lines.push('\t\t};');
}
lines.push('/* End PBXFileReference section */');
lines.push('');

// PBXFrameworksBuildPhase
lines.push('/* Begin PBXFrameworksBuildPhase section */');
for (const [id, label] of [[frameworksAppID, 'FinFlow'], [frameworksTestsID, 'FinFlowTests'], [frameworksUITestsID, 'FinFlowUITests'], [frameworksWidgetID, 'FinFlowWidgets']]) {
  lines.push(`\t\t${id} /* ${label} */ = {`);
  lines.push('\t\t\tisa = PBXFrameworksBuildPhase;');
  lines.push('\t\t\tbuildActionMask = 2147483647;');
  lines.push('\t\t\tfiles = (');
  lines.push('\t\t\t);');
  lines.push('\t\t\trunOnlyForDeploymentPostprocessing = 0;');
  lines.push('\t\t};');
}
lines.push('/* End PBXFrameworksBuildPhase section */');
lines.push('');

// PBXCopyFilesBuildPhase
lines.push('/* Begin PBXCopyFilesBuildPhase section */');
lines.push(`\t\t${embedWidgetPhaseID} /* Embed Foundation Extensions */ = {`);
lines.push('\t\t\tisa = PBXCopyFilesBuildPhase;');
lines.push('\t\t\tbuildActionMask = 2147483647;');
lines.push('\t\t\tdstPath = "";');
lines.push('\t\t\tdstSubfolderSpec = 13;');
lines.push('\t\t\tfiles = (');
lines.push(`\t\t\t\t${widgetEmbedBuildFileID} /* FinFlowWidgets.appex in Embed Foundation Extensions */,`);
lines.push('\t\t\t);');
lines.push('\t\t\tname = "Embed Foundation Extensions";');
lines.push('\t\t\trunOnlyForDeploymentPostprocessing = 0;');
lines.push('\t\t};');
lines.push('/* End PBXCopyFilesBuildPhase section */');
lines.push('');

// PBXGroup
lines.push('/* Begin PBXGroup section */');
for (const group of groups) {
  const comment = group.name ?? 'Main';
  lines.push(`\t\t${group.id} /* ${comment} */ = {`);
  lines.push('\t\t\tisa = PBXGroup;');
  lines.push('\t\t\tchildren = (');
  for (const child of group.children) {
    const ref = fileRefs.find((item) => item.id === child);
    const refComment = ref ? ref.name : (groups.find((item) => item.id === child)?.name ?? '');
    lines.push(`\t\t\t\t${child} /* ${refComment} */,`);
  }
  lines.push('\t\t\t);');
  lines.push('\t\t\tpath = ' + (group.path ? q(group.path) : '""') + ';');
  lines.push('\t\t\tsourceTree = ' + q(group.sourceTree) + ';');
  lines.push('\t\t};');
}
lines.push('/* End PBXGroup section */');
lines.push('');

// PBXNativeTarget
lines.push('/* Begin PBXNativeTarget section */');
lines.push(`\t\t${appTargetID} /* FinFlow */ = {`);
lines.push('\t\t\tisa = PBXNativeTarget;');
lines.push(`\t\t\tbuildConfigurationList = ${appConfigListID} /* Build configuration list for PBXNativeTarget "FinFlow" */;`);
lines.push('\t\t\tbuildPhases = (');
lines.push(`\t\t\t\t${sourcesRootID} /* Sources */,`);
lines.push(`\t\t\t\t${frameworksAppID} /* Frameworks */,`);
lines.push(`\t\t\t\t${resourcesAppID} /* Resources */,`);
lines.push(`\t\t\t\t${embedWidgetPhaseID} /* Embed Foundation Extensions */,`);
lines.push('\t\t\t);');
lines.push('\t\t\tbuildRules = (');
lines.push('\t\t\t);');
lines.push('\t\t\tdependencies = (');
lines.push(`\t\t\t\t${widgetTargetDependencyID} /* PBXTargetDependency */,`);
lines.push('\t\t\t);');
lines.push('\t\t\tname = FinFlow;');
lines.push('\t\t\tproductName = FinFlow;');
lines.push(`\t\t\tproductReference = ${appProductID} /* FinFlow.app */;`);
lines.push('\t\t\tproductType = "com.apple.product-type.application";');
lines.push('\t\t};');
lines.push('');
lines.push(`\t\t${testTargetID} /* FinFlowTests */ = {`);
lines.push('\t\t\tisa = PBXNativeTarget;');
lines.push(`\t\t\tbuildConfigurationList = ${testConfigListID} /* Build configuration list for PBXNativeTarget "FinFlowTests" */;`);
lines.push('\t\t\tbuildPhases = (');
lines.push(`\t\t\t\t${sourcesTestsID} /* Sources */,`);
lines.push(`\t\t\t\t${frameworksTestsID} /* Frameworks */,`);
lines.push(`\t\t\t\t${resourcesTestsID} /* Resources */,`);
lines.push('\t\t\t);');
lines.push('\t\t\tbuildRules = (');
lines.push('\t\t\t);');
lines.push('\t\t\tdependencies = (');
lines.push(`\t\t\t\t${targetDependencyID} /* PBXTargetDependency */,`);
lines.push('\t\t\t);');
lines.push('\t\t\tname = FinFlowTests;');
lines.push('\t\t\tproductName = FinFlowTests;');
lines.push(`\t\t\tproductReference = ${testProductID} /* FinFlowTests.xctest */;`);
lines.push('\t\t\tproductType = "com.apple.product-type.bundle.unit-test";');
lines.push('\t\t};');
lines.push('');
lines.push(`\t\t${uiTestTargetID} /* FinFlowUITests */ = {`);
lines.push('\t\t\tisa = PBXNativeTarget;');
lines.push(`\t\t\tbuildConfigurationList = ${uiTestConfigListID} /* Build configuration list for PBXNativeTarget "FinFlowUITests" */;`);
lines.push('\t\t\tbuildPhases = (');
lines.push(`\t\t\t\t${sourcesUITestsID} /* Sources */,`);
lines.push(`\t\t\t\t${frameworksUITestsID} /* Frameworks */,`);
lines.push(`\t\t\t\t${resourcesUITestsID} /* Resources */,`);
lines.push('\t\t\t);');
lines.push('\t\t\tbuildRules = (');
lines.push('\t\t\t);');
lines.push('\t\t\tdependencies = (');
lines.push(`\t\t\t\t${uiTestTargetDependencyID} /* PBXTargetDependency */,`);
lines.push('\t\t\t);');
lines.push('\t\t\tname = FinFlowUITests;');
lines.push('\t\t\tproductName = FinFlowUITests;');
lines.push(`\t\t\tproductReference = ${uiTestProductID} /* FinFlowUITests.xctest */;`);
lines.push('\t\t\tproductType = "com.apple.product-type.bundle.ui-testing";');
lines.push('\t\t};');
lines.push(`\t\t${widgetTargetID} /* FinFlowWidgets */ = {`);
lines.push('\t\t\tisa = PBXNativeTarget;');
lines.push(`\t\t\tbuildConfigurationList = ${widgetConfigListID} /* Build configuration list for PBXNativeTarget "FinFlowWidgets" */;`);
lines.push('\t\t\tbuildPhases = (');
lines.push(`\t\t\t\t${sourcesWidgetID} /* Sources */,`);
lines.push(`\t\t\t\t${frameworksWidgetID} /* Frameworks */,`);
lines.push(`\t\t\t\t${resourcesWidgetID} /* Resources */,`);
lines.push('\t\t\t);');
lines.push('\t\t\tbuildRules = (');
lines.push('\t\t\t);');
lines.push('\t\t\tdependencies = (');
lines.push('\t\t\t);');
lines.push('\t\t\tname = FinFlowWidgets;');
lines.push('\t\t\tproductName = FinFlowWidgets;');
lines.push(`\t\t\tproductReference = ${widgetProductID} /* FinFlowWidgets.appex */;`);
lines.push('\t\t\tproductType = "com.apple.product-type.app-extension";');
lines.push('\t\t};');
lines.push('/* End PBXNativeTarget section */');
lines.push('');

// PBXProject
lines.push('/* Begin PBXProject section */');
lines.push(`\t\t${projectID} /* Project object */ = {`);
lines.push('\t\t\tisa = PBXProject;');
lines.push('\t\t\tattributes = {');
lines.push('\t\t\t\tBuildIndependentTargetsInParallel = 1;');
lines.push('\t\t\t\tLastSwiftUpdateCheck = 2600;');
lines.push('\t\t\t\tLastUpgradeCheck = 2600;');
lines.push('\t\t\t\tTargetAttributes = {');
lines.push(`\t\t\t\t\t${appTargetID} = {`);
lines.push('\t\t\t\t\t\tCreatedOnToolsVersion = 26.0;');
lines.push('\t\t\t\t\t};');
lines.push(`\t\t\t\t\t${testTargetID} = {`);
lines.push('\t\t\t\t\t\tCreatedOnToolsVersion = 26.0;');
lines.push(`\t\t\t\t\t\tTestTargetID = ${appTargetID};`);
lines.push('\t\t\t\t\t};');
lines.push(`\t\t\t\t\t${uiTestTargetID} = {`);
lines.push('\t\t\t\t\t\tCreatedOnToolsVersion = 26.0;');
lines.push(`\t\t\t\t\t\tTestTargetID = ${appTargetID};`);
lines.push('\t\t\t\t\t};');
lines.push(`\t\t\t\t\t${widgetTargetID} = {`);
lines.push('\t\t\t\t\t\tCreatedOnToolsVersion = 26.0;');
lines.push('\t\t\t\t\t};');
lines.push('\t\t\t\t};');
lines.push('\t\t\t};');
lines.push(`\t\t\tbuildConfigurationList = ${projectConfigListID} /* Build configuration list for PBXProject "FinFlow" */;`);
lines.push('\t\t\tcompatibilityVersion = "Xcode 14.0";');
lines.push('\t\t\tdevelopmentRegion = en;');
lines.push('\t\t\thasScannedForEncodings = 0;');
lines.push('\t\t\tknownRegions = (');
lines.push('\t\t\t\tBase,');
lines.push('\t\t\t\ten,');
lines.push('\t\t\t\t"zh-Hans",');
lines.push('\t\t\t);');
lines.push(`\t\t\tmainGroup = ${mainGroupID};`);
lines.push(`\t\t\tproductRefGroup = ${productGroupID} /* Products */;`);
lines.push('\t\t\tprojectDirPath = "";');
lines.push('\t\t\tprojectRoot = "";');
lines.push('\t\t\ttargets = (');
lines.push(`\t\t\t\t${appTargetID} /* FinFlow */,`);
lines.push(`\t\t\t\t${testTargetID} /* FinFlowTests */,`);
lines.push(`\t\t\t\t${uiTestTargetID} /* FinFlowUITests */,`);
lines.push(`\t\t\t\t${widgetTargetID} /* FinFlowWidgets */,`);
lines.push('\t\t\t);');
lines.push('\t\t};');
lines.push('/* End PBXProject section */');
lines.push('');

// PBXResourcesBuildPhase
lines.push('/* Begin PBXResourcesBuildPhase section */');
lines.push(`\t\t${resourcesAppID} /* Resources */ = {`);
lines.push('\t\t\tisa = PBXResourcesBuildPhase;');
lines.push('\t\t\tbuildActionMask = 2147483647;');
lines.push('\t\t\tfiles = (');
for (const id of appResourceBuildFiles) {
  lines.push(`\t\t\t\t${id} /* Assets.xcassets in Resources */,`);
}
lines.push('\t\t\t);');
lines.push('\t\t\trunOnlyForDeploymentPostprocessing = 0;');
lines.push('\t\t};');
lines.push(`\t\t${resourcesTestsID} /* Resources */ = {`);
lines.push('\t\t\tisa = PBXResourcesBuildPhase;');
lines.push('\t\t\tbuildActionMask = 2147483647;');
lines.push('\t\t\tfiles = (');
lines.push('\t\t\t);');
lines.push('\t\t\trunOnlyForDeploymentPostprocessing = 0;');
lines.push('\t\t};');
lines.push(`\t\t${resourcesUITestsID} /* Resources */ = {`);
lines.push('\t\t\tisa = PBXResourcesBuildPhase;');
lines.push('\t\t\tbuildActionMask = 2147483647;');
lines.push('\t\t\tfiles = (');
lines.push('\t\t\t);');
lines.push('\t\t\trunOnlyForDeploymentPostprocessing = 0;');
lines.push('\t\t};');
lines.push(`\t\t${resourcesWidgetID} /* Resources */ = {`);
lines.push('\t\t\tisa = PBXResourcesBuildPhase;');
lines.push('\t\t\tbuildActionMask = 2147483647;');
lines.push('\t\t\tfiles = (');
lines.push('\t\t\t);');
lines.push('\t\t\trunOnlyForDeploymentPostprocessing = 0;');
lines.push('\t\t};');
lines.push('/* End PBXResourcesBuildPhase section */');
lines.push('');

// PBXSourcesBuildPhase
lines.push('/* Begin PBXSourcesBuildPhase section */');
for (const [id, label, files] of [
  [sourcesRootID, 'Sources', appSourceBuildFiles],
  [sourcesTestsID, 'Sources', testSourceBuildFiles],
  [sourcesUITestsID, 'Sources', uiTestSourceBuildFiles],
  [sourcesWidgetID, 'Sources', widgetSourceBuildFiles]
]) {
  lines.push(`\t\t${id} /* ${label} */ = {`);
  lines.push('\t\t\tisa = PBXSourcesBuildPhase;');
  lines.push('\t\t\tbuildActionMask = 2147483647;');
  lines.push('\t\t\tfiles = (');
  for (const buildFileID of files) {
    const buildFile = buildFiles.find((item) => item.id === buildFileID);
    lines.push(`\t\t\t\t${buildFileID} /* ${buildFile.label} */,`);
  }
  lines.push('\t\t\t);');
  lines.push('\t\t\trunOnlyForDeploymentPostprocessing = 0;');
  lines.push('\t\t};');
}
lines.push('/* End PBXSourcesBuildPhase section */');
lines.push('');

// PBXTargetDependency
lines.push('/* Begin PBXTargetDependency section */');
lines.push(`\t\t${targetDependencyID} /* PBXTargetDependency */ = {`);
lines.push('\t\t\tisa = PBXTargetDependency;');
lines.push(`\t\t\ttarget = ${appTargetID} /* FinFlow */;`);
lines.push(`\t\t\ttargetProxy = ${targetProxyID} /* PBXContainerItemProxy */;`);
lines.push('\t\t};');
lines.push(`\t\t${uiTestTargetDependencyID} /* PBXTargetDependency */ = {`);
lines.push('\t\t\tisa = PBXTargetDependency;');
lines.push(`\t\t\ttarget = ${appTargetID} /* FinFlow */;`);
lines.push(`\t\t\ttargetProxy = ${uiTestTargetProxyID} /* PBXContainerItemProxy */;`);
lines.push('\t\t};');
lines.push(`\t\t${widgetTargetDependencyID} /* PBXTargetDependency */ = {`);
lines.push('\t\t\tisa = PBXTargetDependency;');
lines.push(`\t\t\ttarget = ${widgetTargetID} /* FinFlowWidgets */;`);
lines.push(`\t\t\ttargetProxy = ${widgetTargetProxyID} /* PBXContainerItemProxy */;`);
lines.push('\t\t};');
lines.push('/* End PBXTargetDependency section */');
lines.push('');

// XCBuildConfiguration
lines.push('/* Begin XCBuildConfiguration section */');
function emitConfig(id, name, settings) {
  lines.push(`\t\t${id} /* ${name} */ = {`);
  lines.push('\t\t\tisa = XCBuildConfiguration;');
  lines.push('\t\t\tbuildSettings = {');
  for (const line of settings) {
    if (line.startsWith('\t')) lines.push('\t\t\t\t' + line);
    else lines.push('\t\t\t\t' + line);
  }
  lines.push('\t\t\t};');
  lines.push(`\t\t\tname = ${name};`);
  lines.push('\t\t};');
  lines.push('');
}
emitConfig(projectDebugConfigID, 'Debug', commonProjectSettings.Debug);
emitConfig(projectReleaseConfigID, 'Release', commonProjectSettings.Release);
emitConfig(appDebugConfigID, 'Debug', appTargetSettings);
emitConfig(appReleaseConfigID, 'Release', appTargetSettings);
emitConfig(testDebugConfigID, 'Debug', testTargetSettings);
emitConfig(testReleaseConfigID, 'Release', testTargetSettings);
emitConfig(uiTestDebugConfigID, 'Debug', uiTestTargetSettings);
emitConfig(uiTestReleaseConfigID, 'Release', uiTestTargetSettings);
emitConfig(widgetDebugConfigID, 'Debug', widgetTargetSettings);
emitConfig(widgetReleaseConfigID, 'Release', widgetTargetSettings);
lines.pop();
lines.push('/* End XCBuildConfiguration section */');
lines.push('');

// XCConfigurationList
lines.push('/* Begin XCConfigurationList section */');
function emitConfigList(id, label, debugID, releaseID) {
  lines.push(`\t\t${id} /* Build configuration list for ${label} */ = {`);
  lines.push('\t\t\tisa = XCConfigurationList;');
  lines.push('\t\t\tbuildConfigurations = (');
  lines.push(`\t\t\t\t${debugID} /* Debug */,`);
  lines.push(`\t\t\t\t${releaseID} /* Release */,`);
  lines.push('\t\t\t);');
  lines.push('\t\t\tdefaultConfigurationIsVisible = 0;');
  lines.push('\t\t\tdefaultConfigurationName = Release;');
  lines.push('\t\t};');
}
emitConfigList(projectConfigListID, 'PBXProject "FinFlow"', projectDebugConfigID, projectReleaseConfigID);
emitConfigList(appConfigListID, 'PBXNativeTarget "FinFlow"', appDebugConfigID, appReleaseConfigID);
emitConfigList(testConfigListID, 'PBXNativeTarget "FinFlowTests"', testDebugConfigID, testReleaseConfigID);
emitConfigList(uiTestConfigListID, 'PBXNativeTarget "FinFlowUITests"', uiTestDebugConfigID, uiTestReleaseConfigID);
emitConfigList(widgetConfigListID, 'PBXNativeTarget "FinFlowWidgets"', widgetDebugConfigID, widgetReleaseConfigID);
lines.push('/* End XCConfigurationList section */');
lines.push('\t};');
lines.push(`\trootObject = ${projectID} /* Project object */;`);
lines.push('}');

fs.mkdirSync(outputDir, { recursive: true });
fs.mkdirSync(schemeDir, { recursive: true });
fs.writeFileSync(path.join(outputDir, 'project.pbxproj'), lines.join('\n') + '\n');

const scheme = `<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "2600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "${appTargetID}"
               BuildableName = "FinFlow.app"
               BlueprintName = "FinFlow"
               ReferencedContainer = "container:FinFlow.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "NO"
            buildForProfiling = "NO"
            buildForArchiving = "NO"
            buildForAnalyzing = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "${testTargetID}"
               BuildableName = "FinFlowTests.xctest"
               BlueprintName = "FinFlowTests"
               ReferencedContainer = "container:FinFlow.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "NO"
            buildForProfiling = "NO"
            buildForArchiving = "NO"
            buildForAnalyzing = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "${uiTestTargetID}"
               BuildableName = "FinFlowUITests.xctest"
               BlueprintName = "FinFlowUITests"
               ReferencedContainer = "container:FinFlow.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
         <TestableReference
            skipped = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "${testTargetID}"
               BuildableName = "FinFlowTests.xctest"
               BlueprintName = "FinFlowTests"
               ReferencedContainer = "container:FinFlow.xcodeproj">
            </BuildableReference>
         </TestableReference>
         <TestableReference
            skipped = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "${uiTestTargetID}"
               BuildableName = "FinFlowUITests.xctest"
               BlueprintName = "FinFlowUITests"
               ReferencedContainer = "container:FinFlow.xcodeproj">
            </BuildableReference>
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "${appTargetID}"
            BuildableName = "FinFlow.app"
            BlueprintName = "FinFlow"
            ReferencedContainer = "container:FinFlow.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "${appTargetID}"
            BuildableName = "FinFlow.app"
            BlueprintName = "FinFlow"
            ReferencedContainer = "container:FinFlow.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
`;
fs.writeFileSync(path.join(schemeDir, 'FinFlow.xcscheme'), scheme);

console.log(`Generated ${path.relative(projectRoot, path.join(outputDir, 'project.pbxproj'))}`);
console.log(`App sources: ${appSourceBuildFiles.length}, unit test sources: ${testSourceBuildFiles.length}, UI test sources: ${uiTestSourceBuildFiles.length}, resources: ${appResourceBuildFiles.length}`);
