 # Mount Etna | Messina

The volcano-only revision uses Aeolian Treasure Island’s existing terrain. The shell is **440 × 184 × 660 studs** (Roblox X × Y × Z), down from 530 × 248 × 720. The zigzag passage joins the existing Stromboli maze at the original entrance and floor height.

| File | Contents |
| --- | --- |
| `MountEtna_Volcano.blend` | Editable cone, passage floor, collision proxies, and placement guides. Toggle collections 02 and 03 in the Outliner to see the proxies and guides. |
| `MountEtna_Volcano.fbx` | Vertex-colored basalt shell and a narrow visual floor for the tunnel. The shell uses 12,322 triangles. |
| `MountEtna_Volcano_Collision.fbx` | 21 convex passage proxies and six original cavern boxes. |

The original Blender file and FBXs are available alongside the revision.

## Place the revision in Roblox Studio

1. Import both `MountEtna_Volcano*.fbx` files as models. Set **Scale Unit** to **Studs**. Enable **Insert Using Scene Position**, **Set Pivot to Scene Origin**, and **Use Imported Pivot**. Disable **Merge Meshes** and **Ignore Vertex Colors**, and keep the visuals single-sided. [Roblox Studio Importer](https://create.roblox.com/docs/studio/importer)
2. Position both imports with the shared `EtnaEntranceOrigin` at **(5640, 8.6, −5018)** and zero rotation. The portal faces **+Z**. Put the visual model directly under `MessinaStraitsZone.AeolianTreasureIsland`. Put the collision model inside `StromboliSecretCavern.VolcanoEntryTunnel`, which the maze builder preserves at startup.
3. Set `MountEtna_Shell` and `MountEtna_PassageFloor` to **SmoothPlastic**, with `Anchored = true`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, and `CastShadow = false`. Set `RenderFidelity = Precise`. Set the collision MeshParts to `Anchored = true`, `CanCollide = true`, `CanQuery = true`, `CanTouch = false`, `CastShadow = false`, and `Transparency = 1`. Use **Hull** on each `Entry_*` piece so the mitered bends meet at their actual edges. Use **Box** on the six `Cavern_*` pieces. [Roblox mesh collisions](https://create.roblox.com/docs/workspace/collisions)
4. Back up the old cone and straight-tunnel geometry, then move the overlapping visuals and colliders out of the active island. Keep the `VolcanoEntryTunnel` container and the island’s existing ground. Move the existing crater smoke to **(5648, 138.6, −5424)** and retain its existing ambience tag and settings.

## Fit references

- The corridor has **26 studs of clear width** and **24 studs of headroom**. Its centerline runs through world (X, Z) points `(5640, −5018) → (5640, −5058) → (5598, −5158) → (5682, −5242) → (5640, −5322) → (5640, −5374)`.
- The cavern interior spans **X 5508–5772**, **Z −5626 to −5362**, with **32 studs** of headroom. The passage floor ends at the existing maze’s south edge at **Z −5374**.
- Both FBXs were reimported into Blender to check dimensions, color, surface orientation, convex collision, the continuous floor, bend clearance, and the blocked sightline. In fresh Play Solo, walk both directions from the island approach to the maze, check that the island ground and old geometry clear the passage, and check the silhouette and smoke from the shore. The authored Messina place is required for those in-world checks.
