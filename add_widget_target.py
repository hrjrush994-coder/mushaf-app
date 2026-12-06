#!/usr/bin/env python3
"""Add a WidgetKit app-extension target (MushafWidget) to the Runner project.

Creates:
- ios/MushafWidget group with MushafWidget.swift + Info.plist + entitlements
- PBXNativeTarget "MushafWidget" (app extension, bundle id
  com.yousef.mushaf.MushafWidget) with Sources/Frameworks/Resources phases
- "Embed App Extensions" copy phase in the Runner target + target dependency
- CODE_SIGN_ENTITLEMENTS (App Group group.com.yousef.mushaf) for Runner
  and for the widget target.

Run from anywhere; operates on the project in place. Idempotent-ish: exits
early if a target named MushafWidget already exists.
"""
import sys

sys.path.insert(0, "/home/hatch/.local/lib/python3.12/site-packages")

from pbxproj import XcodeProject
from pbxproj.pbxsections import (
    PBXBuildFile,
    PBXContainerItemProxy,
    PBXCopyFilesBuildPhase,
    PBXFileReference,
    PBXFrameworksBuildPhase,
    PBXGroup,
    PBXNativeTarget,
    PBXResourcesBuildPhase,
    PBXSourcesBuildPhase,
    PBXTargetDependency,
    XCBuildConfiguration,
    XCConfigurationList,
)

PROJECT = "/home/hatch/workspace/mushaf-app/ios/Runner.xcodeproj/project.pbxproj"
APP_GROUP = "group.com.yousef.mushaf"
WIDGET_BUNDLE_ID = "com.yousef.mushaf.MushafWidget"


def new(cls, fields):
    obj = cls().parse({"_id": cls._generate_id(), **fields})
    return obj


def add(project, obj):
    project.objects[obj.get_id()] = obj
    return obj


def main():
    project = XcodeProject.load(PROJECT)
    if project.get_target_by_name("MushafWidget") is not None:
        print("MushafWidget target already exists; nothing to do.")
        return

    runner = project.get_target_by_name("Runner")
    assert runner is not None
    project_obj = project.objects[project.rootObject]
    main_group = project.objects[project_obj.mainGroup]
    products_group = project.objects[project_obj.productRefGroup]

    # ---------- file references ----------
    swift_ref = new(
        PBXFileReference,
        {
            "isa": "PBXFileReference",
            "fileEncoding": 4,
            "lastKnownFileType": "sourcecode.swift",
            "path": "MushafWidget.swift",
            "sourceTree": "<group>",
        },
    )
    plist_ref = new(
        PBXFileReference,
        {
            "isa": "PBXFileReference",
            "lastKnownFileType": "text.plist.xml",
            "path": "Info.plist",
            "sourceTree": "<group>",
        },
    )
    widget_ent_ref = new(
        PBXFileReference,
        {
            "isa": "PBXFileReference",
            "lastKnownFileType": "text.plist.entitlements",
            "path": "MushafWidget.entitlements",
            "sourceTree": "<group>",
        },
    )
    runner_ent_ref = new(
        PBXFileReference,
        {
            "isa": "PBXFileReference",
            "lastKnownFileType": "text.plist.entitlements",
            "path": "Runner.entitlements",
            "sourceTree": "<group>",
        },
    )
    appex_ref = new(
        PBXFileReference,
        {
            "isa": "PBXFileReference",
            "explicitFileType": "wrapper.app-extension",
            "includeInIndex": 0,
            "path": "MushafWidget.appex",
            "sourceTree": "BUILT_PRODUCTS_DIR",
        },
    )
    widgetkit_ref = new(
        PBXFileReference,
        {
            "isa": "PBXFileReference",
            "lastKnownFileType": "wrapper.framework",
            "name": "WidgetKit.framework",
            "path": "System/Library/Frameworks/WidgetKit.framework",
            "sourceTree": "SDKROOT",
        },
    )
    swiftui_ref = new(
        PBXFileReference,
        {
            "isa": "PBXFileReference",
            "lastKnownFileType": "wrapper.framework",
            "name": "SwiftUI.framework",
            "path": "System/Library/Frameworks/SwiftUI.framework",
            "sourceTree": "SDKROOT",
        },
    )
    for ref in (
        swift_ref,
        plist_ref,
        widget_ent_ref,
        runner_ent_ref,
        appex_ref,
        widgetkit_ref,
        swiftui_ref,
    ):
        add(project, ref)

    # ---------- groups ----------
    widget_group = new(
        PBXGroup,
        {
            "isa": "PBXGroup",
            "children": [swift_ref.get_id(), plist_ref.get_id(), widget_ent_ref.get_id()],
            "path": "MushafWidget",
            "sourceTree": "<group>",
        },
    )
    add(project, widget_group)
    main_group.children.append(widget_group.get_id())
    products_group.children.append(appex_ref.get_id())
    # Runner group gets the entitlements file for visibility.
    runner_group = project.objects.get_objects_in_section("PBXGroup")
    for group in runner_group:
        if getattr(group, "path", None) == "Runner":
            group.children.append(runner_ent_ref.get_id())
            break

    # ---------- build files ----------
    swift_build = add(project, PBXBuildFile.create(swift_ref))
    widgetkit_build = add(project, PBXBuildFile.create(widgetkit_ref))
    swiftui_build = add(project, PBXBuildFile.create(swiftui_ref))
    appex_build = add(project, PBXBuildFile.create(appex_ref))

    # ---------- widget build phases ----------
    sources_phase = new(
        PBXSourcesBuildPhase,
        {
            "isa": "PBXSourcesBuildPhase",
            "buildActionMask": 2147483647,
            "files": [swift_build.get_id()],
            "runOnlyForDeploymentPostprocessing": 0,
        },
    )
    frameworks_phase = new(
        PBXFrameworksBuildPhase,
        {
            "isa": "PBXFrameworksBuildPhase",
            "buildActionMask": 2147483647,
            "files": [widgetkit_build.get_id(), swiftui_build.get_id()],
            "runOnlyForDeploymentPostprocessing": 0,
        },
    )
    resources_phase = new(
        PBXResourcesBuildPhase,
        {
            "isa": "PBXResourcesBuildPhase",
            "buildActionMask": 2147483647,
            "files": [],
            "runOnlyForDeploymentPostprocessing": 0,
        },
    )
    for phase in (sources_phase, frameworks_phase, resources_phase):
        add(project, phase)

    # ---------- widget build configurations ----------
    def widget_settings(name, extra):
        base = {
            "APPLICATION_EXTENSION_API_ONLY": "YES",
            "CLANG_ENABLE_MODULES": "YES",
            "CODE_SIGN_ENTITLEMENTS": "MushafWidget/MushafWidget.entitlements",
            "CURRENT_PROJECT_VERSION": 1,
            "INFOPLIST_FILE": "MushafWidget/Info.plist",
            "IPHONEOS_DEPLOYMENT_TARGET": "15.0",
            "LD_RUNPATH_SEARCH_PATHS": [
                "$(inherited)",
                "@executable_path/Frameworks",
                "@executable_path/../../Frameworks",
            ],
            "MARKETING_VERSION": "1.0",
            "PRODUCT_BUNDLE_IDENTIFIER": WIDGET_BUNDLE_ID,
            "PRODUCT_NAME": "$(TARGET_NAME)",
            "SDKROOT": "iphoneos",
            "SKIP_INSTALL": "YES",
            "SWIFT_VERSION": "5.0",
            "TARGETED_DEVICE_FAMILY": "1,2",
        }
        base.update(extra)
        return base

    debug_cfg = new(
        XCBuildConfiguration,
        {
            "isa": "XCBuildConfiguration",
            "buildSettings": widget_settings(
                "Debug",
                {
                    "DEBUG_INFORMATION_FORMAT": "dwarf",
                    "MTL_ENABLE_DEBUG_INFO": "YES",
                    "ONLY_ACTIVE_ARCH": "YES",
                    "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG",
                    "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
                },
            ),
            "name": "Debug",
        },
    )
    release_cfg = new(
        XCBuildConfiguration,
        {
            "isa": "XCBuildConfiguration",
            "buildSettings": widget_settings(
                "Release",
                {
                    "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym",
                    "MTL_ENABLE_DEBUG_INFO": "NO",
                    "SWIFT_COMPILATION_MODE": "wholemodule",
                    "SWIFT_OPTIMIZATION_LEVEL": "-O",
                },
            ),
            "name": "Release",
        },
    )
    profile_cfg = new(
        XCBuildConfiguration,
        {
            "isa": "XCBuildConfiguration",
            "buildSettings": widget_settings(
                "Profile",
                {
                    "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym",
                    "MTL_ENABLE_DEBUG_INFO": "NO",
                    "SWIFT_COMPILATION_MODE": "wholemodule",
                    "SWIFT_OPTIMIZATION_LEVEL": "-O",
                },
            ),
            "name": "Profile",
        },
    )
    for cfg in (debug_cfg, release_cfg, profile_cfg):
        add(project, cfg)
    widget_cfg_list = new(
        XCConfigurationList,
        {
            "isa": "XCConfigurationList",
            "buildConfigurations": [
                debug_cfg.get_id(),
                release_cfg.get_id(),
                profile_cfg.get_id(),
            ],
            "defaultConfigurationIsVisible": 0,
            "defaultConfigurationName": "Release",
        },
    )
    add(project, widget_cfg_list)

    # ---------- widget target ----------
    widget_target = new(
        PBXNativeTarget,
        {
            "isa": "PBXNativeTarget",
            "buildConfigurationList": widget_cfg_list.get_id(),
            "buildPhases": [
                sources_phase.get_id(),
                frameworks_phase.get_id(),
                resources_phase.get_id(),
            ],
            "buildRules": [],
            "dependencies": [],
            "name": "MushafWidget",
            "productName": "MushafWidget",
            "productReference": appex_ref.get_id(),
            "productType": "com.apple.product-type.app-extension",
        },
    )
    add(project, widget_target)

    # ---------- Runner depends on the widget + embeds it ----------
    proxy = new(
        PBXContainerItemProxy,
        {
            "isa": "PBXContainerItemProxy",
            "containerPortal": project_obj.get_id(),
            "proxyType": 1,
            "remoteGlobalIDString": widget_target.get_id(),
            "remoteInfo": "MushafWidget",
        },
    )
    add(project, proxy)
    dependency = new(
        PBXTargetDependency,
        {
            "isa": "PBXTargetDependency",
            "target": widget_target.get_id(),
            "targetProxy": proxy.get_id(),
        },
    )
    add(project, dependency)
    runner.dependencies.append(dependency.get_id())

    embed_phase = new(
        PBXCopyFilesBuildPhase,
        {
            "isa": "PBXCopyFilesBuildPhase",
            "buildActionMask": 2147483647,
            "dstPath": "",
            "dstSubfolderSpec": 13,
            "files": [appex_build.get_id()],
            "name": "Embed App Extensions",
            "runOnlyForDeploymentPostprocessing": 0,
        },
    )
    add(project, embed_phase)
    # Insert the embed phase right after "Embed Frameworks" in Runner.
    phases = list(runner.buildPhases)
    insert_at = len(phases)
    for i, phase_id in enumerate(phases):
        phase = project.objects[phase_id]
        if getattr(phase, "name", None) == "Embed Frameworks":
            insert_at = i + 1
            break
    phases.insert(insert_at, embed_phase.get_id())
    runner.buildPhases = phases

    # ---------- project targets + attributes ----------
    project_obj.targets.append(widget_target.get_id())
    attributes = project_obj.attributes
    target_attrs = attributes.get("TargetAttributes", {})
    target_attrs[widget_target.get_id()] = {"CreatedOnToolsVersion": "16.0"}
    attributes["TargetAttributes"] = target_attrs

    # ---------- entitlements on the Runner target configs ----------
    runner_cfg_list = project.objects[runner.buildConfigurationList]
    for cfg_id in runner_cfg_list.buildConfigurations:
        cfg = project.objects[cfg_id]
        cfg.buildSettings["CODE_SIGN_ENTITLEMENTS"] = "Runner/Runner.entitlements"

    project.save()
    print("MushafWidget target added. Targets now:",
          [t.name for t in project.objects.get_targets()])


if __name__ == "__main__":
    main()
