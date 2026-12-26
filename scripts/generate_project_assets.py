import os
import hashlib
from PIL import Image, ImageDraw

ROOT = r"C:\Users\wilme\.gemini\antigravity\scratch\GitBook"


def draw_cat_book_icon_1024(out_path: str) -> None:
    """
    Render the exact 1024x1024 8-bit RGB (no alpha) AppIcon matching f_005.png:
    - Smooth coral-red vertical gradient (#F04352 -> #D62537)
    - Cute white cat head with smooth curved ears & dark oval eyes peeking behind an open white book
    - Crisp red V-gap separating cat cheeks from the open book top edge
    - Left page with red '<' code bracket, right page with red '>' code bracket
    - Top-right 4-point golden sparkle star (#F6CB4C)
    """
    S = 2048
    grad_img = Image.new("RGB", (1, 512))
    for y in range(512):
        t = y / 511.0
        r = int(241 * (1 - t) + 212 * t)
        g = int(68 * (1 - t) + 37 * t)
        b = int(81 * (1 - t) + 54 * t)
        grad_img.putpixel((0, y), (r, g, b))
    img = grad_img.resize((S, S), Image.Resampling.BILINEAR)

    # Create vector mask layers at 2048x2048 so background gradient shows cleanly through every red gap!
    white = (255, 255, 255, 255)
    clear = (0, 0, 0, 0)
    eye_dark = (24, 19, 21, 255)

    cat_layer = Image.new("RGBA", (S, S), clear)
    cdraw = ImageDraw.Draw(cat_layer)

    # Smooth cat ears (rounded apex triangles without protruding knobs, matching f_005.png)
    def draw_rounded_triangle(drw, pts, radius, color):
        drw.polygon(pts, fill=color)
        for i in range(len(pts)):
            p1 = pts[i]
            p2 = pts[(i + 1) % len(pts)]
            drw.line([p1, p2], fill=color, width=radius * 2)
            drw.ellipse([p1[0] - radius, p1[1] - radius, p1[0] + radius, p1[1] + radius], fill=color)

    draw_rounded_triangle(cdraw, [(560, 840), (635, 480), (915, 635)], 36, white)
    draw_rounded_triangle(cdraw, [(1488, 840), (1413, 480), (1133, 635)], 36, white)

    # Cat head dome
    cdraw.ellipse([515, 555, 1533, 1250], fill=white)

    # Dark oval eyes
    cdraw.ellipse([795, 765, 892, 895], fill=eye_dark)
    cdraw.ellipse([1156, 765, 1253, 895], fill=eye_dark)

    # Carve out the open-book silhouette + red V-collar margin from the cat layer so background gradient shows cleanly
    collar_cut = [
        (300, 920),
        (780, 912),
        (1024, 1046),
        (1268, 912),
        (1748, 920),
        (1748, 1850),
        (300, 1850),
    ]
    cdraw.polygon(collar_cut, fill=clear)

    # Book layer (two crisp white open pages with curved outer corners & angled inner spine)
    book_layer = Image.new("RGBA", (S, S), clear)
    bdraw = ImageDraw.Draw(book_layer)

    # Left page
    bdraw.rounded_rectangle([375, 965, 840, 1575], radius=88, fill=white)
    bdraw.polygon([(740, 965), (984, 1098), (984, 1668), (740, 1575)], fill=white)

    # Right page
    bdraw.rounded_rectangle([1208, 965, 1673, 1575], radius=88, fill=white)
    bdraw.polygon([(1308, 965), (1064, 1098), (1064, 1668), (1308, 1575)], fill=white)

    # Punch out '<' on Left Page & '>' on Right Page to reveal true gradient red underneath!
    def punch_capsule(drw, p1, p2, width):
        drw.line([p1, p2], fill=clear, width=width)
        r = width // 2
        drw.ellipse([p1[0] - r, p1[1] - r, p1[0] + r, p1[1] + r], fill=clear)
        drw.ellipse([p2[0] - r, p2[1] - r, p2[0] + r, p2[1] + r], fill=clear)

    lw = 82
    punch_capsule(bdraw, (780, 1185), (575, 1310), lw)
    punch_capsule(bdraw, (575, 1310), (780, 1435), lw)

    punch_capsule(bdraw, (1268, 1185), (1473, 1310), lw)
    punch_capsule(bdraw, (1473, 1310), (1268, 1435), lw)

    # Golden 4-point sparkle star in top-right (matching f_005.png)
    star_layer = Image.new("RGBA", (S, S), clear)
    sdraw = ImageDraw.Draw(star_layer)
    cx, cy = 1615, 485
    outer, inner = 142, 46
    star_pts = [
        (cx, cy - outer),
        (cx + inner, cy - inner),
        (cx + outer, cy),
        (cx + inner, cy + inner),
        (cx, cy + outer),
        (cx - inner, cy + inner),
        (cx - outer, cy),
        (cx - inner, cy - inner),
    ]
    sdraw.polygon(star_pts, fill=(247, 204, 76, 255))

    comp = img.convert("RGBA")
    comp = Image.alpha_composite(comp, cat_layer)
    comp = Image.alpha_composite(comp, book_layer)
    comp = Image.alpha_composite(comp, star_layer)

    final_img = comp.resize((1024, 1024), Image.Resampling.LANCZOS).convert("RGB")
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    final_img.save(out_path, format="PNG", optimize=True)


def uid(seed: str) -> str:
    return hashlib.md5(seed.encode("utf-8")).hexdigest()[:24].upper()


def generate_xcodeproj() -> None:
    assets_dir = os.path.join(ROOT, "GitBook", "Assets.xcassets")
    icon_dir = os.path.join(assets_dir, "AppIcon.appiconset")
    os.makedirs(icon_dir, exist_ok=True)

    with open(os.path.join(assets_dir, "Contents.json"), "w", encoding="utf-8") as f:
        f.write('{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n')

    with open(os.path.join(icon_dir, "Contents.json"), "w", encoding="utf-8") as f:
        f.write(
            '{\n  "images" : [\n    {\n      "filename" : "AppIcon.png",\n      "idiom" : "universal",\n      "platform" : "ios",\n      "size" : "1024x1024"\n    }\n  ],\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n'
        )

    icon_path = os.path.join(icon_dir, "AppIcon.png")
    draw_cat_book_icon_1024(icon_path)

    # Discover all Swift files under GitBook/
    swift_rel_paths = []
    src_root = os.path.join(ROOT, "GitBook")
    for dirpath, _, filenames in os.walk(src_root):
        for fn in sorted(filenames):
            if fn.endswith(".swift"):
                rel = os.path.relpath(os.path.join(dirpath, fn), ROOT).replace("\\", "/")
                swift_rel_paths.append(rel)
    swift_rel_paths.sort()

    proj_id = uid("PBXProject_GitBook")
    target_id = uid("PBXNativeTarget_GitBook")
    main_group_id = uid("MainGroup_GitBook")
    products_group_id = uid("ProductsGroup_GitBook")
    sources_phase_id = uid("SourcesPhase_GitBook")
    resources_phase_id = uid("ResourcesPhase_GitBook")
    frameworks_phase_id = uid("FrameworksPhase_GitBook")
    app_product_id = uid("GitBook.app")
    proj_cfg_list_id = uid("ProjConfigList_GitBook")
    proj_dbg_id = uid("ProjDebug_GitBook")
    proj_rel_id = uid("ProjRelease_GitBook")
    tgt_cfg_list_id = uid("TargetConfigList_GitBook")
    tgt_dbg_id = uid("TargetDebug_GitBook")
    tgt_rel_id = uid("TargetRelease_GitBook")

    assets_file_ref = uid("FileRef_Assets.xcassets")
    assets_build_file = uid("BuildFile_Assets.xcassets")
    plist_file_ref = uid("FileRef_Info.plist")

    file_refs = []
    build_files = []
    source_build_ids = []

    for rel in swift_rel_paths:
        fref = uid(f"FileRef_{rel}")
        bref = uid(f"BuildFile_{rel}")
        name = os.path.basename(rel)
        file_refs.append((fref, name, rel, "sourcecode.swift"))
        build_files.append((bref, fref, name))
        source_build_ids.append((bref, name))

    pbx_build_file_lines = [
        f"\t\t{bref} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {fref} /* {name} */; }};"
        for bref, fref, name in build_files
    ]
    pbx_build_file_lines.append(
        f"\t\t{assets_build_file} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {assets_file_ref} /* Assets.xcassets */; }};"
    )

    pbx_file_ref_lines = [
        f"\t\t{app_product_id} /* GitBook.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = GitBook.app; sourceTree = BUILT_PRODUCTS_DIR; }};",
        f"\t\t{assets_file_ref} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; name = Assets.xcassets; path = GitBook/Assets.xcassets; sourceTree = \"<group>\"; }};",
        f"\t\t{plist_file_ref} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; name = Info.plist; path = GitBook/Info.plist; sourceTree = \"<group>\"; }};",
    ]
    for fref, name, rel, ftype in file_refs:
        pbx_file_ref_lines.append(
            f"\t\t{fref} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = {ftype}; name = {name}; path = {rel}; sourceTree = \"<group>\"; }};"
        )

    group_children = [
        f"\t\t\t\t{plist_file_ref} /* Info.plist */,",
        f"\t\t\t\t{assets_file_ref} /* Assets.xcassets */,",
    ] + [f"\t\t\t\t{fref} /* {name} */," for fref, name, _, _ in file_refs] + [
        f"\t\t\t\t{products_group_id} /* Products */,"
    ]

    sources_entries = "\n".join([f"\t\t\t\t{bref} /* {name} in Sources */," for bref, name in source_build_ids])

    pbxproj = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{

/* Begin PBXBuildFile section */
{chr(10).join(pbx_build_file_lines)}
/* End PBXBuildFile section */

/* Begin PBXFileReference section */
{chr(10).join(pbx_file_ref_lines)}
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		{frameworks_phase_id} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		{main_group_id} = {{
			isa = PBXGroup;
			children = (
{chr(10).join(group_children)}
			);
			sourceTree = "<group>";
		}};
		{products_group_id} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{app_product_id} /* GitBook.app */,
			);
			name = Products;
			sourceTree = "<group>";
		}};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{target_id} /* GitBook */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {tgt_cfg_list_id} /* Build configuration list for PBXNativeTarget "GitBook" */;
			buildPhases = (
				{sources_phase_id} /* Sources */,
				{frameworks_phase_id} /* Frameworks */,
				{resources_phase_id} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = GitBook;
			productName = GitBook;
			productReference = {app_product_id} /* GitBook.app */;
			productType = "com.apple.product-type.application";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{proj_id} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1540;
				LastUpgradeCheck = 1540;
			}};
			buildConfigurationList = {proj_cfg_list_id} /* Build configuration list for PBXProject "GitBook" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = zh_CN;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				zh_CN,
				Base,
			);
			mainGroup = {main_group_id};
			productRefGroup = {products_group_id} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{target_id} /* GitBook */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{resources_phase_id} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{assets_build_file} /* Assets.xcassets in Resources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{sources_phase_id} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{sources_entries}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
		{proj_dbg_id} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				SDKROOT = iphoneos;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
				SWIFT_VERSION = 5.0;
			}};
			name = Debug;
		}};
		{proj_rel_id} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				SDKROOT = iphoneos;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_OPTIMIZATION_LEVEL = "-O";
				SWIFT_VERSION = 5.0;
			}};
			name = Release;
		}};
		{tgt_dbg_id} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 3;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = GitBook/Info.plist;
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.2.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.wilmer.gitbook.discovery;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = 1;
			}};
			name = Debug;
		}};
		{tgt_rel_id} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 3;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = GitBook/Info.plist;
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.2.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.wilmer.gitbook.discovery;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = 1;
			}};
			name = Release;
		}};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{proj_cfg_list_id} /* Build configuration list for PBXProject "GitBook" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{proj_dbg_id} /* Debug */,
				{proj_rel_id} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{tgt_cfg_list_id} /* Build configuration list for PBXNativeTarget "GitBook" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{tgt_dbg_id} /* Debug */,
				{tgt_rel_id} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */
	}};
	rootObject = {proj_id} /* Project object */;
}}
"""
    xcodeproj_dir = os.path.join(ROOT, "GitBook.xcodeproj")
    scheme_dir = os.path.join(xcodeproj_dir, "xcshareddata", "xcschemes")
    os.makedirs(scheme_dir, exist_ok=True)

    with open(os.path.join(xcodeproj_dir, "project.pbxproj"), "w", encoding="utf-8") as f:
        f.write(pbxproj)

    scheme_xml = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1540"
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
               BlueprintIdentifier = "{target_id}"
               BuildableName = "GitBook.app"
               BlueprintName = "GitBook"
               ReferencedContainer = "container:GitBook.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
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
            BlueprintIdentifier = "{target_id}"
            BuildableName = "GitBook.app"
            BlueprintName = "GitBook"
            ReferencedContainer = "container:GitBook.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""
    with open(os.path.join(scheme_dir, "GitBook.xcscheme"), "w", encoding="utf-8") as f:
        f.write(scheme_xml)

    print(f"Generated AppIcon.png (1024x1024 RGB) and GitBook.xcodeproj with {len(swift_rel_paths)} Swift files.")


if __name__ == "__main__":
    generate_xcodeproj()
