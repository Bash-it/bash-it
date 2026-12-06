.. _components:

Managing components
^^^^^^^^^^^^^^^^^^^

Use ``bash-it show`` to list available aliases, completions, or plugins and
whether each one is enabled:

.. code-block:: bash

   bash-it show aliases
   bash-it show completions
   bash-it show plugins

Add ``--verbose`` (or ``-v``) to include the project URL in the listing:

.. code-block:: bash

   bash-it show plugins --verbose

Use ``bash-it help`` to display the help metadata provided by components:

.. code-block:: bash

   bash-it help aliases
   bash-it help completions
   bash-it help plugins

``bash-it help aliases`` also accepts an alias group name, for example
``bash-it help aliases git``. Plugin help is displayed in a pager.

.. _enable_disable:

Enabling and disabling components
---------------------------------

Enable one or more components with ``bash-it enable`` and disable them with
``bash-it disable``. The component type can be ``alias``, ``completion``, or
``plugin`` (plural forms are also accepted):

.. code-block:: bash

   bash-it enable plugin git
   bash-it enable alias git
   bash-it disable completion docker
   bash-it disable plugin git tmux

Use ``all`` in place of a component name to enable or disable every component
of that type:

.. code-block:: bash

   bash-it enable completion all
   bash-it disable plugin all

The ``enable`` and ``disable`` commands run :ref:`migrate` automatically.
If ``BASH_IT_AUTOMATIC_RELOAD_AFTER_CONFIG_CHANGE`` is set to a non-null value,
Bash-it also reloads after changing components. Otherwise, run
``bash-it reload`` or open a new shell for the change to take effect.

.. _version:

Checking the installed version
------------------------------

Show whether this checkout is a stable release or a development build, along
with its tag or commit and a link to compare it with upstream:

.. code-block:: bash

   bash-it version
