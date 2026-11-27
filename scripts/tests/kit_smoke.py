"""Start Kit headless, load extensions, exit.

The soname failures only show up once Kit starts, not when importing isaaclab.
"""

from isaacsim import SimulationApp

simulation_app = SimulationApp({"headless": True})

import omni.kit.app  # noqa: E402  (must come after SimulationApp)

kit_app = omni.kit.app.get_app()
for _ in range(10):
    kit_app.update()

print("kit-smoke: extensions loaded")
simulation_app.close()
